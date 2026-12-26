//! Rules one at a time, over positions built by hand. Whole matches live in `tests/`.
//! IDs such as T07 refer to the table in the design document.

mod cards;
mod city;
mod credit;
mod dev;
mod jail;
mod removal;
mod talks;
mod trade;
mod train;
mod valuation;
mod works;

use std::sync::Arc;

use sa_domain::{CardId, LogicalTime, Money, PlayerId, PropertyId};
use sa_economy::{Account, Transfer};

use super::{Game, Phase};
use crate::{Content, GameCommand, GameError, GameEvent, Goals, Sector, Space};

const T0: LogicalTime = LogicalTime(0);
const ANA: PlayerId = PlayerId(0);
const BIA: PlayerId = PlayerId(1);
const CAIO: PlayerId = PlayerId(2);

fn money(reais: i64) -> Money {
    Money::from_cents(reais * 100).unwrap()
}

/// Three players at the start, with the shipped data. Ana is in turn.
fn table() -> Game {
    let content = Arc::new(Content::embedded().unwrap());
    Game::new(content, Goals::default(), &[ANA, BIA, CAIO], 7).unwrap()
}

/// The `nth` street (0 to 2) of a neighbourhood.
fn street(neighborhood: usize, nth: usize) -> PropertyId {
    let content = Content::embedded().unwrap();
    content.board.streets_of(neighborhood)[nth]
}

impl Game {
    fn run(&mut self, actor: PlayerId, command: GameCommand) -> Result<Vec<GameEvent>, GameError> {
        let before = self.clone();
        let result = self.handle(actor, command, T0);
        if result.is_err() {
            assert_eq!(*self, before, "a refusal changed the state");
        }
        self.check_invariants().unwrap();
        result
    }

    fn give(&mut self, player: PlayerId, properties: &[PropertyId]) {
        for &property in properties {
            self.set_owner(property, Some(player));
        }
    }

    fn set_cash(&mut self, player: PlayerId, reais: i64) {
        let (all, amount) = (self.balance(player), money(reais));
        let (account, bank) = (Account::Player(player), Account::Bank);
        let empty = Transfer {
            from: account,
            to: bank,
            amount: all,
        };
        let fill = Transfer {
            from: bank,
            to: account,
            amount,
        };
        self.ledger.apply(&[empty, fill]).unwrap();
    }

    /// Puts the player in turn on a space, as if the dice had led there.
    fn land(&mut self, space: usize) -> Vec<GameEvent> {
        let mut events = Vec::new();
        self.last_dice = Some([3, 4]);
        self.move_to(self.turn, space);
        let next = self.resolve_space(self.turn, space, &mut events).unwrap();
        self.proceed(next, &mut events).unwrap();
        self.check_invariants().unwrap();
        events
    }

    fn find_card(&self, code: &str) -> CardId {
        let is_it = |id: &CardId| self.content.chance.get(*id).unwrap().code == code;
        self.deck
            .iter()
            .find(is_it)
            .expect("no copy left in the deck")
    }

    /// Puts a card in somebody's hand.
    fn deal(&mut self, player: PlayerId, code: &str) -> CardId {
        let card = self.find_card(code);
        self.deck.take(card);
        self.player_mut(player).unwrap().hand.push(card);
        card
    }

    /// Lands on the first chance space with a known card on top of the deck.
    fn draw(&mut self, code: &str) -> Vec<GameEvent> {
        let card = self.find_card(code);
        self.deck.put_on_top(card);
        let spaces = &self.content.board.spaces;
        let chance = |space: &Space| matches!(space, Space::Chance { .. });
        self.land(spaces.iter().position(chance).unwrap())
    }

    fn visit(&mut self, property: PropertyId) -> Vec<GameEvent> {
        self.land(self.content.board.properties()[property.index()].space)
    }

    fn company(&self, sector: Sector) -> PropertyId {
        self.content.board.company(sector).unwrap()
    }

    /// Everyone rolls nothing and passes until the turn is back with the same player.
    fn full_round(&mut self) -> Vec<GameEvent> {
        let (start, mut events) = (self.turn, Vec::new());
        loop {
            self.phase = Phase::AwaitingEndTurn;
            events.extend(self.run(self.turn, GameCommand::EndTurn).unwrap());
            if self.turn == start {
                return events;
            }
        }
    }
}
