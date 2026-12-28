//! A running match: who plays, when it pauses and what happens to absent players.

use std::collections::BTreeSet;
use std::sync::Arc;

use sa_domain::{LogicalTime, Money, PlayerId};
use sa_gameplay::{Game, GameCommand, GameEvent, Phase};
use sa_protocol::{MatchStart, PauseView, RoomError, ServerMessage};

use super::seat::PAUSE_BUDGET_MS;
use super::votes::{LONG_ABSENCE_MS, LONG_DECISION_MS};
use super::{Output, Room, WallMs};

/// Leaves the table time to see each automatic move.
const AUTOPILOT_PACE_MS: u64 = 1_200;
pub(super) const BOT_PACE_MS: u64 = AUTOPILOT_PACE_MS;
/// With nobody connected, a standalone server ends after this long. A managed room waits
/// for as long as the host's game stays open.
const ABANDONED_AFTER_MS: u64 = 10 * 60_000;
/// How long everybody watches the Christmas train come, and leave. Nobody loses time to it.
const TRAIN_ARRIVES_MS: u64 = 16_000;
const TRAIN_LEAVES_MS: u64 = 5_000;

pub(super) struct Play {
    pub(super) game: Game,
    clock: MatchClock,
    revision: u64,
    /// When the player in turn last changed or acted.
    last_step: WallMs,
    /// What the table waits for, and since when in match time.
    decision: (u32, PlayerId, Phase, bool),
    decision_since: LogicalTime,
    /// When the dispute that holds the table started. That time is not of whoever is in turn.
    window_since: Option<LogicalTime>,
    /// The whole table watches something until then.
    hold_until: Option<WallMs>,
    /// Whether the room already knows that it may vote.
    skip_announced: bool,
    pub(super) skip_votes: BTreeSet<PlayerId>,
}

/// Match time. It stops during pauses, which preserves what is left of each window.
struct MatchClock {
    elapsed: u64,
    running_since: Option<WallMs>,
}

impl MatchClock {
    fn now(&self, wall: WallMs) -> LogicalTime {
        let running = self
            .running_since
            .map_or(0, |since| wall.saturating_sub(since));
        LogicalTime(self.elapsed + running)
    }

    /// Returns whether the state changed.
    fn set_running(&mut self, running: bool, wall: WallMs) -> bool {
        if running == self.running_since.is_some() {
            return false;
        }
        self.elapsed = self.now(wall).0;
        self.running_since = running.then_some(wall);
        true
    }
}

impl Play {
    fn new(game: Game, now: WallMs) -> Self {
        let clock = MatchClock {
            elapsed: 0,
            running_since: Some(now),
        };
        Self {
            decision: decision_of(&game),
            decision_since: LogicalTime::default(),
            window_since: None,
            hold_until: None,
            skip_announced: false,
            skip_votes: BTreeSet::new(),
            game,
            clock,
            revision: 1,
            last_step: now,
        }
    }

    pub(super) fn time(&self, now: WallMs) -> LogicalTime {
        self.clock.now(now)
    }

    /// Starts counting again when the table waits for something else. Offers and conversation do
    /// not count as a decision. Returns whether a vote was cut short.
    fn note_decision(&mut self, now: WallMs) -> bool {
        let time = self.time(now);
        if self.game.window_is_open() {
            self.window_since.get_or_insert(time);
        } else if let Some(since) = self.window_since.take() {
            self.decision_since = self.decision_since.plus(since.millis_until(time));
        }
        let decision = decision_of(&self.game);
        if decision == self.decision {
            return false;
        }
        self.decision = decision;
        self.decision_since = time;
        self.window_since = self.window_since.map(|_| time);
        self.skip_votes.clear();
        std::mem::take(&mut self.skip_announced)
    }

    fn skip_from(&self) -> LogicalTime {
        self.decision_since.plus(LONG_DECISION_MS)
    }

    const fn is_held(&self, now: WallMs) -> bool {
        matches!(self.hold_until, Some(until) if until > now)
    }
}

/// What the table waits for. Asking for installments or for a discount is still the same debt,
/// or whoever owes could go on asking and never run out of time. Entering or leaving a forced
/// debt deadline counts as a new state so any skip vote is cleared.
fn decision_of(game: &Game) -> (u32, PlayerId, Phase, bool) {
    let phase = match game.phase() {
        Phase::AwaitingPayment { mut debt } => {
            debt.proposed_installments = None;
            debt.amount = Money::ZERO;
            Phase::AwaitingPayment { debt }
        }
        phase => phase,
    };
    (
        game.round(),
        game.turn(),
        phase,
        game.debt_deadline().is_some(),
    )
}

impl Room {
    pub(super) fn start_match(&mut self, me: PlayerId, now: WallMs) -> Result<(), &'static str> {
        self.check_host(me).map_err(RoomError::code)?;
        self.check_lobby().map_err(RoomError::code)?;
        if self.seats.len() < 2 {
            return Err(RoomError::NotEnoughPlayers.code());
        }
        // Starting is the host's way of being ready.
        if self.seats.iter().any(|seat| seat.id != me && !seat.ready) {
            return Err(RoomError::NotReady.code());
        }
        let mut players: Vec<PlayerId> = self.seats.iter().map(|seat| seat.id).collect();
        // Whoever opened the room has the first seat. Chance says who plays first, and the others
        // follow in the order of the table.
        let first = (self.entropy)() % players.len() as u64;
        players.rotate_left(usize::try_from(first).unwrap_or(0));
        let seed = (self.entropy)();
        let content = Arc::clone(&self.content);
        let game = Game::new(content, self.goals, &players, seed).map_err(|error| error.code())?;
        self.play = Some(Play::new(game, now));
        self.votes.clear();
        for seat in &mut self.seats {
            seat.pause_left = PAUSE_BUDGET_MS;
        }
        self.announce_room(now);
        for (id, link) in self.linked_seats() {
            if let Some(start) = self.match_start(id, now) {
                let start = Box::new(start);
                let message = ServerMessage::MatchStarted { start };
                self.output.push_back(Output::Send(link, Box::new(message)));
            }
        }
        Ok(())
    }

    pub(super) fn play_command(
        &mut self,
        me: PlayerId,
        command: GameCommand,
        now: WallMs,
    ) -> Result<(), &'static str> {
        self.tick(now);
        let play = self.play.as_mut().ok_or(RoomError::NoMatch.code())?;
        let in_turn = play.game.turn() == me;
        if play.clock.running_since.is_none() {
            return Err(RoomError::MatchPaused.code());
        }
        let time = play.clock.now(now);
        let events = play
            .game
            .handle(me, command, time)
            .map_err(|error| error.code())?;
        // Only the player in turn restarts the pace, or others could hold the autopilot.
        if in_turn {
            play.last_step = now;
        }
        self.publish(events, now);
        Ok(())
    }

    /// Resolves expired windows and moves for absent players.
    pub(super) fn run_match(&mut self, now: WallMs) {
        if self.is_abandoned(now) {
            self.output.push_back(Output::Shutdown);
            return;
        }
        let show_is_over = self
            .play
            .as_mut()
            .and_then(|play| play.hold_until.take_if(|until| *until <= now))
            .is_some();
        if show_is_over {
            // The countdowns stood still meanwhile. Everybody gets the right ones.
            self.publish(Vec::new(), now);
        }
        let Some(play) = self.play.as_mut() else {
            return;
        };
        if play.clock.running_since.is_none() {
            return;
        }
        let events = play.game.advance(play.clock.now(now));
        if !events.is_empty() {
            play.last_step = now;
            self.publish(events, now);
        }
        if !self.settle_skip(now) && self.slow_player(now).is_some() {
            self.announce_skip(now);
        }
        if self.autopilot_due().is_some_and(|due| due <= now) {
            self.run_autopilot(now);
        }
        self.run_bots(now);
    }

    /// When [`Room::tick`] must run next, even if nobody sends anything.
    #[must_use]
    pub fn next_deadline(&self, now: WallMs) -> Option<WallMs> {
        let play = self.play.as_ref()?;
        let is_held = play.is_held(now);
        if play.clock.running_since.is_none() && !is_held && self.waiting_for(now).is_none() {
            // The pause ended while another event was being handled.
            return Some(now);
        }
        let pauses = self
            .seats
            .iter()
            .filter_map(|seat| seat.pause_ends())
            .filter(|&at| at > now);
        let window = play
            .game
            .next_deadline()
            .filter(|_| play.clock.running_since.is_some())
            .map(|at| now + play.clock.now(now).millis_until(at));
        let autopilot = self
            .autopilot_due()
            .filter(|_| play.clock.running_since.is_some());
        let bots = self
            .bots_due()
            .filter(|_| play.clock.running_since.is_some());
        let skip = play.clock.running_since.and(Some(play.skip_from()));
        let skip = skip
            .filter(|_| {
                !play.skip_announced
                    && !play.game.window_is_open()
                    && play.game.debt_deadline().is_none()
            })
            .map(|at| now + play.clock.now(now).millis_until(at));
        let abandoned = self.abandoned_at();
        let hold = play.hold_until.filter(|_| is_held);
        pauses
            .chain(hold)
            .chain(skip)
            .chain(window)
            .chain(autopilot)
            .chain(bots)
            .chain(abandoned)
            .min()
    }

    /// Stops or resumes match time according to who is absent. Returns whether it changed.
    pub(super) fn refresh_pause(&mut self, now: WallMs) -> bool {
        let waiting = self.waiting_for(now).is_some();
        self.play.as_mut().is_some_and(|play| {
            let changed = play.clock.set_running(!waiting && !play.is_held(now), now);
            if changed {
                play.last_step = now;
            }
            changed
        })
    }

    pub(super) fn pause_view(&self, now: WallMs) -> Option<PauseView> {
        let (waiting_for, until) = self.waiting_for(now)?;
        Some(PauseView {
            waiting_for,
            remaining_ms: until.saturating_sub(now),
        })
    }

    pub(super) fn match_start(&self, me: PlayerId, now: WallMs) -> Option<MatchStart> {
        let play = self.play.as_ref()?;
        Some(MatchStart {
            board: self.content.board.clone(),
            credit: self.content.rules.credit.clone(),
            property_spaces: self
                .content
                .board
                .properties()
                .iter()
                .map(|it| it.space)
                .collect(),
            salary: self.content.rules.salary,
            revision: play.revision,
            season: self.content.season.clone(),
            view: play.game.view_for(me, play.clock.now(now)),
        })
    }

    /// The absence that holds the match, and until when.
    fn waiting_for(&self, now: WallMs) -> Option<(PlayerId, WallMs)> {
        let play = self.play.as_ref()?;
        let nobody_home = self.seats.iter().all(|seat| seat.link.is_none());
        self.seats
            .iter()
            .filter(|seat| play.game.is_active(seat.id))
            .filter_map(|seat| seat.pause_ends().map(|until| (seat.id, until)))
            .filter(|(_, until)| nobody_home || *until > now)
            .max_by_key(|(_, until)| *until)
    }

    fn autopilot_due(&self) -> Option<WallMs> {
        let play = self.play.as_ref()?;
        let absent_since = self.absent_since(play.game.turn())?;
        let pace = play.last_step + AUTOPILOT_PACE_MS;
        if play.game.autopilot(false).is_some() {
            return Some(pace);
        }
        // Stuck on a debt: the only move left is to give up, much later.
        play.game
            .autopilot(true)
            .map(|_| pace.max(absent_since + LONG_ABSENCE_MS))
    }

    fn run_autopilot(&mut self, now: WallMs) {
        let Some(play) = self.play.as_mut() else {
            return;
        };
        let player = play.game.turn();
        // `autopilot_due` already waited long enough for the drastic option.
        let Some(command) = play.game.autopilot(true) else {
            return;
        };
        let time = play.clock.now(now);
        play.last_step = now;
        match play.game.handle(player, command, time) {
            Ok(events) => self.publish(events, now),
            Err(error) => {
                tracing::warn!(%error, player = player.0, "autopilot command refused");
            }
        }
    }

    /// Whoever holds the table for too long. Nobody does while it is paused.
    pub(super) fn slow_player(&self, now: WallMs) -> Option<PlayerId> {
        let play = self.play.as_ref()?;
        play.clock.running_since?;
        if play.game.window_is_open() || play.game.debt_deadline().is_some() {
            return None;
        }
        (play.time(now) >= play.skip_from()).then(|| play.game.turn())
    }

    fn announce_skip(&mut self, now: WallMs) {
        let is_news = self
            .play
            .as_mut()
            .is_some_and(|play| !std::mem::replace(&mut play.skip_announced, true));
        if is_news {
            self.announce_room(now);
        }
    }

    pub(super) fn skip_slow_player(&mut self, now: WallMs) -> bool {
        let Some(play) = self.play.as_mut() else {
            return false;
        };
        // A sabotage on the table is settled first. Then the votes count again.
        let Ok(events) = play.game.skip_turn(play.clock.now(now)) else {
            return false;
        };
        play.last_step = now;
        tracing::info!("turn skipped by vote");
        self.publish(events, now);
        true
    }

    /// Whether this number already belongs to somebody of the match, in it or out of it.
    pub(super) fn has_played(&self, id: PlayerId) -> bool {
        self.play.as_ref().is_some_and(|it| it.game.knows(id))
    }

    /// Whoever arrives in the middle of a match gets into it, or nowhere.
    pub(super) fn join_match(&mut self, me: PlayerId, now: WallMs) -> Result<(), RoomError> {
        let Some(play) = self.play.as_mut() else {
            return Ok(());
        };
        let Ok(events) = play.game.add_player(me) else {
            self.remove_seat(me);
            return Err(RoomError::MatchInProgress);
        };
        // The others need to know who it is before they read that somebody arrived. The newcomer
        // gets the whole match with the welcome.
        let link = self.seat_mut(me).and_then(|seat| seat.link.take());
        self.announce_room(now);
        self.publish(events, now);
        if let Some(seat) = self.seat_mut(me) {
            seat.link = link;
        }
        Ok(())
    }

    pub(super) fn is_playing(&self, id: PlayerId) -> bool {
        self.play.as_ref().is_some_and(|it| it.game.is_active(id))
    }

    pub(super) fn remove_from_match(&mut self, target: PlayerId, now: WallMs) {
        let Some(play) = self.play.as_mut() else {
            return;
        };
        match play.game.remove_player(target) {
            Ok(events) => {
                play.last_step = now;
                tracing::info!(player = target.0, "voted out");
                self.refresh_pause(now);
                self.publish(events, now);
            }
            Err(error) => tracing::warn!(%error, player = target.0, "removal refused"),
        }
    }

    /// Sends the news and a fresh private view to everyone, then closes a finished match.
    pub(super) fn publish(&mut self, events: Vec<GameEvent>, now: WallMs) {
        let links = self.linked_seats();
        let Some(play) = self.play.as_mut() else {
            return;
        };
        play.revision += 1;
        let time = play.clock.now(now);
        for (id, link) in links {
            let message = ServerMessage::MatchUpdated {
                revision: play.revision,
                events: events.clone(),
                view: Box::new(play.game.view_for(id, time)),
            };
            self.output.push_back(Output::Send(link, Box::new(message)));
        }
        let vote_ended = play.note_decision(now);
        let hold = events.iter().find_map(|event| match event {
            GameEvent::GiftTrainArrived { .. } => Some(TRAIN_ARRIVES_MS),
            GameEvent::GiftTrainLeft { .. } => Some(TRAIN_LEAVES_MS),
            _ => None,
        });
        if let Some(hold) = hold {
            play.hold_until = Some(now + hold);
            play.clock.set_running(false, now);
        }
        if matches!(play.game.phase(), Phase::Finished { .. }) {
            self.return_to_lobby(now);
        } else if vote_ended {
            self.announce_room(now);
        }
    }

    /// Puts an arranged game in the place of the current one. Its time may have been skipped.
    pub(super) fn replace_game(&mut self, game: Game, is_new: bool, skipped: u64, now: WallMs) {
        match self.play.as_mut().filter(|_| !is_new) {
            Some(play) => play.game = game,
            None => self.play = Some(Play::new(game, now)),
        }
        if let Some(play) = self.play.as_mut() {
            play.clock.elapsed += skipped;
            play.last_step = now;
            play.note_decision(now);
        }
    }

    fn return_to_lobby(&mut self, now: WallMs) {
        self.play = None;
        let absent: Vec<PlayerId> = self
            .seats
            .iter()
            .filter(|seat| seat.absent_since.is_some() && !self.owns_room(seat.id))
            .map(|seat| seat.id)
            .collect();
        for id in absent {
            self.remove_seat(id);
        }
        for seat in &mut self.seats {
            seat.ready = false;
        }
        self.announce_room(now);
    }

    fn linked_seats(&self) -> Vec<(PlayerId, super::LinkId)> {
        self.seats
            .iter()
            .filter_map(|seat| Some((seat.id, seat.link?)))
            .collect()
    }

    pub(super) fn absent_since(&self, id: PlayerId) -> Option<WallMs> {
        self.seats.iter().find(|seat| seat.id == id)?.absent_since
    }

    fn abandoned_at(&self) -> Option<WallMs> {
        self.play.as_ref().filter(|_| !self.is_managed())?;
        let last_exit = self.seats.iter().map(|seat| seat.absent_since).max()?;
        let everyone_left = self.seats.iter().all(|seat| seat.link.is_none());
        last_exit
            .filter(|_| everyone_left)
            .map(|since| since + ABANDONED_AFTER_MS)
    }

    fn is_abandoned(&self, now: WallMs) -> bool {
        self.abandoned_at().is_some_and(|at| at <= now)
    }
}
