//! The developer mode: one person on this computer commands every seat and arranges the table.
//! A room only listens to this when it was opened for it. See `ServerConfig::dev`.

use std::sync::Arc;

use sa_domain::{GameRng, LogicalTime, PlayerId, PropertyId};
use sa_gameplay::{
    Game, GameCommand, GameError, GameEvent, Phase, RuleError, TableChange, simulation,
};
use sa_protocol::{CHARACTER_COUNT, DevStep, RoomError};

use super::play::BOT_PACE_MS;
use super::seat::{CommandLog, PAUSE_BUDGET_MS, Seat};
use super::{Room, WallMs};

/// Who fills the other seats. One name is as long as names can be, to test the screens.
const NAMES: [&str; 8] = [
    "Ana",
    "Bia",
    "Caio",
    "Maximiliana Rosa",
    "Edu",
    "Fernanda",
    "Gui",
    "Helena",
];
/// One new offer out of this many chances, so the table does not become a street market.
const OFFER_ODDS: u64 = 12;

/// The other seats, when they play by themselves.
pub(super) struct Bots {
    rng: GameRng,
    next_at: WallMs,
    mind: simulation::Mind,
}

/// Everything a list of steps changes, kept apart until all of them worked.
struct Draft {
    game: Option<Game>,
    /// How many seats a new match has. Absent while the match is the same one.
    players: Option<u8>,
    viewer: PlayerId,
    skipped: u64,
    bots: Option<bool>,
    events: Vec<GameEvent>,
}

impl Room {
    pub(super) fn run_dev(
        &mut self,
        me: PlayerId,
        steps: Vec<DevStep>,
        now: WallMs,
    ) -> Result<(), &'static str> {
        if !self.config.dev {
            return Err(RoomError::DevOnly.code());
        }
        let started = self.play.as_ref().map(|play| play.time(now));
        let mut draft = Draft {
            game: self.play.as_ref().map(|play| play.game.clone()),
            players: None,
            viewer: me,
            skipped: 0,
            bots: None,
            events: Vec::new(),
        };
        for step in steps {
            self.sketch(&mut draft, step, started.unwrap_or_default())?;
        }
        self.settle_draft(me, draft, now);
        Ok(())
    }

    fn sketch(
        &mut self,
        draft: &mut Draft,
        step: DevStep,
        started: LogicalTime,
    ) -> Result<(), &'static str> {
        if let DevStep::Restart { players } = step {
            let seats: Vec<PlayerId> = (0..players).map(PlayerId).collect();
            let seed = (self.entropy)();
            let game = Game::new(Arc::clone(&self.content), self.goals, &seats, seed);
            draft.game = Some(game.map_err(|error| error.code())?);
            draft.players = Some(players);
            draft.skipped = 0;
            draft.events.clear();
            if draft.viewer.0 >= players {
                draft.viewer = PlayerId(0);
            }
            return Ok(());
        }
        let game = draft.game.as_mut().ok_or(RoomError::NoMatch.code())?;
        let base = if draft.players.is_some() {
            LogicalTime::default()
        } else {
            started
        };
        let time = base.plus(draft.skipped);
        match step {
            DevStep::Restart { .. } => {}
            DevStep::Become { player } => {
                if !game
                    .view_for(player, time)
                    .players
                    .iter()
                    .any(|it| it.id == player)
                {
                    return Err(RoomError::NoMatch.code());
                }
                draft.viewer = player;
            }
            DevStep::Bots { enabled } => draft.bots = Some(enabled),
            DevStep::Skip { ms } => {
                draft.skipped = draft.skipped.saturating_add(ms);
                draft.events.extend(game.advance(base.plus(draft.skipped)));
            }
            DevStep::Play { player, command } => {
                let events = game.handle(player, *command, time);
                draft.events.extend(events.map_err(|error| error.code())?);
            }
            DevStep::UseCard {
                player,
                code,
                target_property,
            } => {
                let events = use_card(game, player, &code, target_property, time);
                draft.events.extend(events.map_err(|error| error.code())?);
            }
            DevStep::Arrange { change } => {
                let events = game.arrange(&change);
                draft.events.extend(events.map_err(|error| error.code())?);
            }
        }
        Ok(())
    }

    fn settle_draft(&mut self, me: PlayerId, draft: Draft, now: WallMs) {
        let is_new = draft.players.is_some();
        if let Some(players) = draft.players {
            self.fill_seats(players);
        }
        let is_moving = draft.viewer != me;
        if is_moving && let Some(link) = self.seat_mut(me).and_then(|seat| seat.link.take()) {
            if let Some(seat) = self.seat_mut(draft.viewer) {
                seat.link = Some(link);
            }
            self.host = Some(draft.viewer);
        }
        if let Some(players) = draft.players {
            self.seats.retain(|seat| seat.id.0 < players);
        }
        if let Some(enabled) = draft.bots {
            self.bots = enabled.then(|| Bots {
                rng: GameRng::from_seed((self.entropy)()),
                next_at: now + BOT_PACE_MS,
                mind: simulation::Mind::default(),
            });
        }
        if let Some(game) = draft.game {
            self.replace_game(game, is_new, draft.skipped, now);
        }
        if is_new || is_moving {
            self.announce_room(now);
            self.welcome(draft.viewer, now);
        }
        // A new table is seen as it is, without the story of how it was arranged.
        if !is_new && (!is_moving || !draft.events.is_empty()) {
            self.publish(draft.events, now);
        }
    }

    /// Invented people for the seats that nobody has. They count as present.
    fn fill_seats(&mut self, players: u8) {
        for id in (0..players).map(PlayerId) {
            if self.seats.iter().any(|seat| seat.id == id) {
                continue;
            }
            let is_free = |name: &&str| self.seats.iter().all(|seat| seat.name != **name);
            let name = NAMES.into_iter().find(|name| is_free(name));
            let character =
                (0..CHARACTER_COUNT).find(|&it| self.seats.iter().all(|seat| seat.character != it));
            self.seats.push(Seat {
                id,
                name: name.unwrap_or("Fulano").into(),
                character: character.unwrap_or_default(),
                ready: true,
                token: format!("{:016x}{:016x}", (self.entropy)(), (self.entropy)()),
                link: None,
                log: CommandLog::default(),
                absent_since: None,
                pause_left: PAUSE_BUDGET_MS,
            });
        }
        self.seats.sort_by_key(|seat| seat.id);
    }

    pub(super) fn bots_due(&self) -> Option<WallMs> {
        self.play.as_ref()?;
        self.bots.as_ref().map(|bots| bots.next_at)
    }

    /// One careless move of somebody who is not the person watching.
    pub(super) fn run_bots(&mut self, now: WallMs) {
        let (Some(bots), Some(play)) = (self.bots.as_mut(), self.play.as_mut()) else {
            return;
        };
        if bots.next_at > now {
            return;
        }
        bots.next_at = now + BOT_PACE_MS;
        let game = &play.game;
        bots.mind.stuck = match game.phase() {
            Phase::AwaitingPayment { .. } => bots.mind.stuck + 1,
            _ => 0,
        };
        let others: Vec<PlayerId> = self
            .seats
            .iter()
            .filter(|seat| seat.link.is_none() && game.is_active(seat.id))
            .map(|seat| seat.id)
            .collect();
        let answer = others.iter().find_map(|&id| {
            Some((
                id,
                simulation::bot_answer(game, id, bots.mind, &mut bots.rng)?,
            ))
        });
        let turn = game.turn();
        let choice = answer
            .or_else(|| {
                let command = others
                    .contains(&turn)
                    .then(|| simulation::bot_turn(game, bots.mind, &mut bots.rng))??;
                Some((turn, command))
            })
            .or_else(|| {
                let id = *others.get(bots.rng.below(OFFER_ODDS) as usize)?;
                Some((
                    id,
                    simulation::bot_offer(game, id, bots.mind, &mut bots.rng)?,
                ))
            });
        // Bots are careless on purpose: a refusal is just a move that did not happen.
        if let Some((id, command)) = choice
            && let Ok(events) = play.game.handle(id, command, play.time(now))
        {
            self.publish(events, now);
        }
    }
}

fn use_card(
    game: &mut Game,
    player: PlayerId,
    code: &str,
    target_property: Option<PropertyId>,
    time: LogicalTime,
) -> Result<Vec<GameEvent>, GameError> {
    let held = |game: &Game| {
        let hand = game.view_for(player, time).my_cards;
        hand.into_iter().find(|card| card.code == code)
    };
    if held(game).is_none() {
        game.arrange(&TableChange::Card {
            player,
            code: code.into(),
        })?;
    }
    let card = held(game).ok_or(RuleError::UnknownCard)?.id;
    let command = if game.is_under_attack() {
        GameCommand::UseDefense { card }
    } else {
        GameCommand::PlayCard {
            card,
            target_property,
            target_player: None,
        }
    };
    game.handle(player, command, time)
}
