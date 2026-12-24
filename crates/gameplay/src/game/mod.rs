//! Match state. `handle` and `advance` are the only ways to change it.

mod negotiation;
mod turn;
mod victory;

use std::sync::Arc;

use sa_contracts::Negotiation;
use sa_domain::{Dice, GameRng, LogicalTime, Money, PlayerId, PropertyId};
use sa_economy::{Ledger, quote, rent};
use serde::{Deserialize, Serialize};

use crate::{
    Board, GameCommand, GameError, GameEvent, Goals, PropertyView, PublicPlayer, RuleError, Rules,
};

/// An obligation the current player could not pay on the spot. No creditor means the bank.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Debt {
    pub creditor: Option<PlayerId>,
    pub amount: Money,
}

/// What the match expects from the player in turn.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum Phase {
    AwaitingRoll,
    AwaitingPurchase { property: PropertyId },
    AwaitingPayment { debt: Debt },
    AwaitingEndTurn,
    Finished { winner: PlayerId },
}

#[derive(Clone, Debug, PartialEq, Eq)]
struct Player {
    id: PlayerId,
    position: usize,
    bankrupt: bool,
}

#[derive(Clone, Debug, PartialEq, Eq)]
struct Title {
    owner: Option<PlayerId>,
    quote: Money,
    rent: Money,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Game {
    board: Arc<Board>,
    rules: Arc<Rules>,
    goals: Goals,
    rng: GameRng,
    ledger: Ledger,
    players: Vec<Player>,
    titles: Vec<Title>,
    turn: PlayerId,
    phase: Phase,
    last_dice: Option<Dice>,
    negotiations: Vec<Negotiation>,
    next_negotiation: u32,
}

impl Game {
    /// Starts a match. Seats play in the given order.
    pub fn new(
        board: Arc<Board>,
        rules: Arc<Rules>,
        goals: Goals,
        seats: &[PlayerId],
        seed: u64,
    ) -> Result<Self, GameError> {
        let first = *seats.first().ok_or(RuleError::InvalidSetup)?;
        let unique: std::collections::BTreeSet<_> = seats.iter().collect();
        if !(2..=6).contains(&seats.len()) || unique.len() != seats.len() {
            return Err(RuleError::InvalidSetup.into());
        }
        goals.check(&rules, &board)?;
        let titles = board
            .properties()
            .iter()
            .map(|property| {
                let quote = quote(property.reference_price, &[])?;
                Ok(Title {
                    owner: None,
                    quote,
                    rent: rent(quote, rules.rent_rate)?,
                })
            })
            .collect::<Result<_, GameError>>()?;
        Ok(Self {
            ledger: Ledger::open(seats.iter().copied(), rules.starting_cash)?,
            players: seats
                .iter()
                .map(|&id| Player {
                    id,
                    position: 0,
                    bankrupt: false,
                })
                .collect(),
            titles,
            rng: GameRng::from_seed(seed),
            turn: first,
            phase: Phase::AwaitingRoll,
            last_dice: None,
            negotiations: Vec::new(),
            next_negotiation: 1,
            board,
            rules,
            goals,
        })
    }

    /// Runs one command entirely or not at all.
    ///
    /// Call [`Game::advance`] with the same `now` first, so expired windows are resolved
    /// before the command is judged.
    pub fn handle(
        &mut self,
        actor: PlayerId,
        command: GameCommand,
        now: LogicalTime,
    ) -> Result<Vec<GameEvent>, GameError> {
        // The state is a few hundred bytes. Working on a copy makes every command atomic.
        let mut next = self.clone();
        let mut events = next.execute(actor, command, now)?;
        next.settle_goals(&mut events);
        *self = next;
        Ok(events)
    }

    fn execute(
        &mut self,
        actor: PlayerId,
        command: GameCommand,
        now: LogicalTime,
    ) -> Result<Vec<GameEvent>, GameError> {
        if self.is_finished() {
            return Err(RuleError::MatchFinished.into());
        }
        if self.player(actor)?.bankrupt {
            return Err(RuleError::OutOfMatch.into());
        }
        let mut events = Vec::new();
        match command {
            GameCommand::RollDice => self.roll_dice(actor, &mut events),
            GameCommand::BuyProperty => self.buy_property(actor, &mut events),
            GameCommand::DeclinePurchase => self.decline_purchase(actor, &mut events),
            GameCommand::PayDebt => self.pay_debt(actor, &mut events),
            GameCommand::DeclareBankruptcy => self.declare_bankruptcy(actor, &mut events),
            GameCommand::EndTurn => self.end_turn(actor, &mut events),
            GameCommand::PublishOffer { owner, terms } => {
                self.publish_offer(actor, owner, terms, &mut events)
            }
            GameCommand::CounterOffer {
                negotiation,
                version,
                terms,
            } => self.counter_offer(actor, negotiation, version, terms, &mut events),
            GameCommand::AcceptOffer {
                negotiation,
                version,
            } => self.accept_offer(actor, negotiation, version, now, &mut events),
            GameCommand::CloseOffer { negotiation } => {
                self.close_offer(actor, negotiation, &mut events)
            }
            GameCommand::Intervene { negotiation, terms } => {
                self.intervene(actor, negotiation, terms, now, &mut events)
            }
            GameCommand::ChooseOffer {
                negotiation,
                offer,
                version,
            } => self.choose_offer(actor, negotiation, offer, version, &mut events),
            GameCommand::KeepProperty { negotiation } => {
                self.keep_property(actor, negotiation, &mut events)
            }
        }?;
        Ok(events)
    }

    #[must_use]
    pub const fn goals(&self) -> Goals {
        self.goals
    }

    #[must_use]
    pub const fn turn(&self) -> PlayerId {
        self.turn
    }

    #[must_use]
    pub const fn phase(&self) -> Phase {
        self.phase
    }

    #[must_use]
    pub const fn is_finished(&self) -> bool {
        matches!(self.phase, Phase::Finished { .. })
    }

    #[must_use]
    pub const fn last_dice(&self) -> Option<Dice> {
        self.last_dice
    }

    /// Private information: send it only to its owner.
    #[must_use]
    pub fn balance(&self, player: PlayerId) -> Money {
        self.ledger.balance(player)
    }

    #[must_use]
    pub fn negotiations(&self) -> &[Negotiation] {
        &self.negotiations
    }

    #[must_use]
    pub fn is_active(&self, player: PlayerId) -> bool {
        self.player(player).is_ok_and(|player| !player.bankrupt)
    }

    pub(crate) fn public_players(&self) -> Vec<PublicPlayer> {
        self.players
            .iter()
            .map(|player| PublicPlayer {
                id: player.id,
                position: player.position,
                bankrupt: player.bankrupt,
                neighborhoods: self.whole_neighborhoods(player.id),
            })
            .collect()
    }

    pub(crate) fn property_views(&self) -> Vec<PropertyView> {
        self.titles
            .iter()
            .map(|title| PropertyView {
                owner: title.owner,
                quote: title.quote,
                rent: title.rent,
            })
            .collect()
    }

    /// Checks what must hold after every command. Used by tests and simulations.
    pub fn check_invariants(&self) -> Result<(), String> {
        if !self.ledger.is_balanced() {
            return Err("money was created or lost".into());
        }
        for title in &self.titles {
            if title.owner.is_some_and(|owner| !self.is_active(owner)) {
                return Err("a title belongs to someone out of the match".into());
            }
        }
        for player in self.players.iter().filter(|player| player.bankrupt) {
            if !self.balance(player.id).is_zero() {
                return Err(format!("{:?} is bankrupt and still has cash", player.id));
            }
        }
        if !self.is_finished() && !self.is_active(self.turn) {
            return Err("the turn belongs to someone out of the match".into());
        }
        if self
            .negotiations
            .iter()
            .filter(|item| is_in_window(item))
            .count()
            > 1
        {
            return Err("more than one window is open".into());
        }
        Ok(())
    }

    fn player(&self, id: PlayerId) -> Result<&Player, RuleError> {
        self.players
            .iter()
            .find(|player| player.id == id)
            .ok_or(RuleError::NotInMatch)
    }

    fn title(&self, property: PropertyId) -> Result<&Title, RuleError> {
        self.titles
            .get(property.index())
            .ok_or(RuleError::TitleUnavailable)
    }
}

const fn is_in_window(negotiation: &Negotiation) -> bool {
    matches!(negotiation.stage(), sa_contracts::Stage::Window { .. })
}
