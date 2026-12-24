//! Movement, purchases from the bank and the order of turns.

use sa_domain::{Money, PlayerId, PropertyId};
use sa_economy::{Account, Transfer};

use super::{Debt, Game, Outcome, Phase};
use crate::{FinishReason, GameError, GameEvent, RuleError, Space};

impl Game {
    pub(super) fn roll_dice(&mut self, actor: PlayerId, events: &mut Vec<GameEvent>) -> Outcome {
        self.check_turn(actor)?;
        if self.phase != Phase::AwaitingRoll {
            return Err(RuleError::WrongPhase.into());
        }
        // Everyone watches a dispute, so the table does not move meanwhile.
        if self.window_is_open() {
            return Err(RuleError::WindowOpen.into());
        }
        let dice = self.rng.roll();
        let from = self.player(actor)?.position;
        let walked = from + usize::from(dice[0]) + usize::from(dice[1]);
        let to = walked % self.content.board.spaces.len();
        self.move_to(actor, to);
        self.last_dice = Some(dice);
        events.push(GameEvent::DiceRolled {
            player: actor,
            dice,
            from,
            to,
        });
        for _ in 0..walked / self.content.board.spaces.len() {
            let amount = self.content.rules.salary;
            self.pay(Account::Bank, Account::Player(actor), amount)?;
            events.push(GameEvent::SalaryPaid {
                player: actor,
                amount,
            });
        }
        let next = self.resolve_space(actor, to, events)?;
        self.proceed(next, events)
    }

    pub(super) fn buy_property(&mut self, actor: PlayerId, events: &mut Vec<GameEvent>) -> Outcome {
        let property = self.check_purchase(actor)?;
        let price = self.quote(property);
        self.pay(Account::Player(actor), Account::Bank, price)?;
        self.set_owner(property, Some(actor));
        self.phase = Phase::AwaitingEndTurn;
        events.push(GameEvent::PropertyBought {
            player: actor,
            property,
            price,
        });
        Ok(())
    }

    pub(super) fn decline_purchase(
        &mut self,
        actor: PlayerId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let property = self.check_purchase(actor)?;
        self.phase = Phase::AwaitingEndTurn;
        events.push(GameEvent::PurchaseDeclined {
            player: actor,
            property,
        });
        Ok(())
    }

    pub(super) fn end_turn(&mut self, actor: PlayerId, events: &mut Vec<GameEvent>) -> Outcome {
        self.check_turn(actor)?;
        if self.phase != Phase::AwaitingEndTurn {
            return Err(RuleError::WrongPhase.into());
        }
        self.pass_turn(events)
    }

    pub(super) fn pay(&mut self, from: Account, to: Account, amount: Money) -> Outcome {
        Ok(self.ledger.apply(&[Transfer { from, to, amount }])?)
    }

    /// Works follow the street to a new owner. The bank demolishes them.
    pub(super) fn set_owner(&mut self, property: PropertyId, owner: Option<PlayerId>) {
        if let Some(title) = self.titles.get_mut(property.index()) {
            title.owner = owner;
            if owner.is_none() {
                title.building = None;
            }
        }
    }

    /// Applies the space where the player stopped and tells what the turn does next.
    pub(super) fn resolve_space(
        &mut self,
        actor: PlayerId,
        space: usize,
        events: &mut Vec<GameEvent>,
    ) -> Result<Phase, GameError> {
        if let Some(property) = self.content.board.property_at(space) {
            let owner = self.title(property)?.owner;
            if owner.is_none() {
                return Ok(Phase::AwaitingPurchase { property });
            }
            if owner != Some(actor) {
                let debt = Debt {
                    creditor: owner,
                    amount: self.visit_price(property, self.last_dice),
                    property: Some(property),
                    ..Debt::default()
                };
                self.charge(actor, debt);
            }
            return Ok(Phase::AwaitingEndTurn);
        }
        match self.content.board.spaces[space] {
            Space::Tax { amount, .. } => {
                let debt = Debt {
                    amount,
                    ..Debt::default()
                };
                self.charge(actor, debt);
            }
            Space::Refund { amount, .. } => {
                self.pay(Account::Bank, Account::Player(actor), amount)?;
                events.push(GameEvent::RefundPaid {
                    player: actor,
                    amount,
                });
            }
            _ => {}
        }
        Ok(Phase::AwaitingEndTurn)
    }

    pub(super) fn pass_turn(&mut self, events: &mut Vec<GameEvent>) -> Outcome {
        let seats = self.players.len();
        let current = self
            .players
            .iter()
            .position(|player| player.id == self.turn)
            .unwrap_or(0);
        let next = (1..=seats)
            .map(|step| (current + step) % seats)
            .find(|&seat| !self.players[seat].bankrupt);
        let Some(next) = next else { return Ok(()) };
        self.turn = self.players[next].id;
        if self.players.iter().filter(|it| !it.bankrupt).count() == 1 {
            self.finish(self.turn, FinishReason::LastStanding, events);
            return Ok(());
        }
        if next <= current {
            self.round += 1;
            events.push(GameEvent::RoundStarted { round: self.round });
        }
        self.built_this_turn.clear();
        events.push(GameEvent::TurnStarted { player: self.turn });
        self.charge_installments(self.turn);
        self.proceed(Phase::AwaitingRoll, events)
    }

    pub(super) fn move_to(&mut self, actor: PlayerId, position: usize) {
        if let Some(player) = self.players.iter_mut().find(|player| player.id == actor) {
            player.position = position;
        }
    }

    pub(super) fn check_turn(&self, actor: PlayerId) -> Result<(), RuleError> {
        if self.turn == actor {
            Ok(())
        } else {
            Err(RuleError::NotYourTurn)
        }
    }

    fn check_purchase(&self, actor: PlayerId) -> Result<PropertyId, RuleError> {
        self.check_turn(actor)?;
        match self.phase {
            Phase::AwaitingPurchase { property } => Ok(property),
            _ => Err(RuleError::WrongPhase),
        }
    }
}
