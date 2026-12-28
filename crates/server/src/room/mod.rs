//! One room: seats, lobby, match and absences. Time is a parameter and output is a queue,
//! so tests can play hours of disconnections instantly.

mod dev;
mod lobby;
mod play;
mod seat;
mod votes;

use std::collections::VecDeque;
use std::sync::Arc;

use sa_domain::PlayerId;
use sa_protocol::{
    Entry, MemberView, RoomAnnouncement, RoomCommand, RoomError, RoomStage, RoomView, ServerMessage,
};

use sa_gameplay::{Content, Goals};

use crate::config::ServerConfig;
use dev::Bots;
use lobby::Newcomer;
use play::Play;
use seat::{Replay, Seat};
use votes::RemovalVotes;

/// Identifies one TCP connection. A returning player gets a new one.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord)]
pub struct LinkId(pub u64);

/// Milliseconds since the server started, from a monotonic clock.
pub type WallMs = u64;

#[derive(Debug, PartialEq)]
pub enum Output {
    Send(LinkId, Box<ServerMessage>),
    /// Deliver what is queued for this link, explain why if there is a reason, then close it.
    Hangup(LinkId, Option<RoomError>),
    /// The host does not want this person here.
    Expelled(PlayerId),
    /// The room is over for everyone.
    Shutdown,
}

/// Source of unpredictable numbers for tokens and dice.
pub type Entropy = Box<dyn FnMut() -> u64 + Send>;

pub struct Room {
    config: ServerConfig,
    content: Arc<Content>,
    entropy: Entropy,
    seats: Vec<Seat>,
    host: Option<PlayerId>,
    goals: Goals,
    play: Option<Play>,
    votes: RemovalVotes,
    /// Only in the developer mode.
    bots: Option<Bots>,
    output: VecDeque<Output>,
}

impl Room {
    #[must_use]
    pub fn new(config: ServerConfig, content: Content, entropy: Entropy) -> Self {
        Self {
            goals: content.rules.default_goals,
            content: Arc::new(in_todays_season(content, &config)),
            config,
            entropy,
            seats: Vec::new(),
            host: None,
            play: None,
            votes: RemovalVotes::new(),
            bots: None,
            output: VecDeque::new(),
        }
    }

    #[must_use]
    pub const fn is_in_match(&self) -> bool {
        self.play.is_some()
    }

    /// Whether this person is connected now.
    #[must_use]
    pub fn is_here(&self, id: PlayerId) -> bool {
        let mut seats = self.seats.iter();
        seats.any(|seat| seat.id == id && seat.link.is_some())
    }

    /// Next instruction for the network layer.
    pub fn next_output(&mut self) -> Option<Output> {
        self.output.pop_front()
    }

    /// Gives a seat to a new connection, or takes an old seat back.
    pub fn enter(
        &mut self,
        link: LinkId,
        entry: Entry,
        now: WallMs,
    ) -> Result<PlayerId, RoomError> {
        let me = match entry {
            Entry::Join {
                name,
                password,
                host_token,
                character,
            } => {
                let newcomer = Newcomer {
                    name,
                    password,
                    host_token,
                    character,
                };
                let me = self.join(link, &newcomer)?;
                self.join_match(me, now)?;
                me
            }
            Entry::Resume { session_token } => self.resume(link, &session_token, now)?,
        };
        self.refresh_pause(now);
        self.welcome(me, now);
        self.announce_room(now);
        Ok(me)
    }

    /// Runs a command once. A repeated `seq` only gets the original answer again.
    pub fn command(&mut self, link: LinkId, seq: u64, command: RoomCommand, now: WallMs) {
        // The link may have been replaced while this command was in flight.
        let Some(me) = self.seat_of(link).map(|seat| seat.id) else {
            return;
        };
        let error = match self.seat_mut(me).map(|seat| seat.log.lookup(seq)) {
            Some(Replay::Known(error)) => error,
            Some(Replay::Forgotten) => Some(RoomError::StaleCommand.code()),
            Some(Replay::New) => {
                let error = self.execute(me, command, now).err();
                if let Some(seat) = self.seat_mut(me) {
                    seat.log.record(seq, error);
                }
                error
            }
            None => return,
        };
        let reply = ServerMessage::Reply {
            seq,
            error: error.map(str::to_owned),
        };
        self.output.push_back(Output::Send(link, Box::new(reply)));
    }

    /// Reports a closed connection. Ignored if the player already came back on another one.
    pub fn disconnected(&mut self, link: LinkId, now: WallMs) {
        let Some(me) = self.seat_of(link).map(|seat| seat.id) else {
            return;
        };
        self.drop_link(me, now);
    }

    /// Runs everything that is due: windows, pauses and the autopilot.
    pub fn tick(&mut self, now: WallMs) {
        if self.refresh_pause(now) {
            self.announce_room(now);
        }
        self.run_match(now);
    }

    fn execute(
        &mut self,
        me: PlayerId,
        command: RoomCommand,
        now: WallMs,
    ) -> Result<(), &'static str> {
        match command {
            RoomCommand::Play { command } => self.play_command(me, *command, now),
            RoomCommand::SetReady { ready } => self.set_ready(me, ready, now).map_err(code),
            RoomCommand::SetCharacter { character } => {
                self.set_character(me, character, now).map_err(code)
            }
            RoomCommand::VoteRemoval { player, remove } => {
                self.vote_removal(me, player, remove, now).map_err(code)
            }
            RoomCommand::VoteSkip { skip } => self.vote_skip(me, skip, now).map_err(code),
            RoomCommand::SetGoals { goals } => self.set_goals(me, goals, now),
            RoomCommand::StartMatch => self.start_match(me, now),
            RoomCommand::Dev { steps } => self.run_dev(me, steps, now),
            RoomCommand::Kick { player } => self.kick(me, player, now).map_err(code),
            RoomCommand::GoOn => self.go_on(me, now).map_err(code),
            RoomCommand::CloseRoom => self.close_room(me).map_err(code),
            RoomCommand::Leave => {
                self.leave(me, now);
                Ok(())
            }
        }
    }

    fn view(&self, now: WallMs) -> RoomView {
        RoomView {
            name: self.config.room_name.clone(),
            max_players: self.config.max_players,
            has_password: self.config.password.is_some(),
            goals: self.goals,
            stage: if self.play.is_some() {
                RoomStage::Match
            } else {
                RoomStage::Lobby
            },
            host: self.host,
            members: self
                .seats
                .iter()
                .map(|seat| MemberView {
                    id: seat.id,
                    name: seat.name.clone(),
                    character: seat.character,
                    ready: seat.ready,
                    connected: seat.absent_since.is_none(),
                    absent_ms: seat.absent_since.map(|since| now.saturating_sub(since)),
                })
                .collect(),
            pause: self.pause_view(now),
            removal_votes: self.vote_views(now),
            skip_vote: self.skip_view(now),
        }
    }

    /// What people looking for rooms may know.
    #[must_use]
    pub fn announcement(&self, port: u16) -> RoomAnnouncement {
        let players = u8::try_from(self.seats.len()).unwrap_or(u8::MAX);
        let (name, max_players) = (self.config.room_name.clone(), self.config.max_players);
        let mut announcement = RoomAnnouncement::new(name, players, max_players, port);
        announcement.has_password = self.config.password.is_some();
        announcement.in_match = self.play.is_some();
        announcement
    }

    fn announce_room(&mut self, now: WallMs) {
        let room = self.view(now);
        for link in self.seats.iter().filter_map(|seat| seat.link) {
            let message = ServerMessage::RoomChanged { room: room.clone() };
            self.output.push_back(Output::Send(link, Box::new(message)));
        }
    }

    fn welcome(&mut self, me: PlayerId, now: WallMs) {
        let room = self.view(now);
        let current_match = self.match_start(me, now).map(Box::new);
        let Some(seat) = self.seats.iter().find(|seat| seat.id == me) else {
            return;
        };
        let Some(link) = seat.link else { return };
        let message = ServerMessage::Welcome {
            server_version: env!("CARGO_PKG_VERSION").into(),
            me,
            session_token: seat.token.clone(),
            last_seq: seat.log.last_seq(),
            room,
            current_match,
        };
        self.output.push_back(Output::Send(link, Box::new(message)));
    }

    fn seat_of(&self, link: LinkId) -> Option<&Seat> {
        self.seats.iter().find(|seat| seat.link == Some(link))
    }

    fn seat_mut(&mut self, id: PlayerId) -> Option<&mut Seat> {
        self.seats.iter_mut().find(|seat| seat.id == id)
    }
}

/// The cards of the holiday of today join the decks, if there is one. The developer mode has
/// them all at hand.
fn in_todays_season(content: Content, config: &ServerConfig) -> Content {
    if config.dev {
        return content.in_every_season();
    }
    let Some(today) = config.today else {
        return content;
    };
    let season = content.season_on(today);
    let special = season.and_then(|code| content.in_season(code).ok());
    let content = special.unwrap_or(content);
    if content.train_runs_on(today) {
        content.with_train()
    } else {
        content
    }
}

fn code(error: RoomError) -> &'static str {
    error.code()
}
