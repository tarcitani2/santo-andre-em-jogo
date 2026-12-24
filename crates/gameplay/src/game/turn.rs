//! Movement, purchases from the bank, obligations and bankruptcy.

use sa_domain::{Money, PlayerId, PropertyId};
use sa_economy::{Account, Transfer};

use super::{Debt, Game, Phase};
use crate::{FinishReason, GameError, GameEvent, RuleError, Space};

type Outcome = Result<(), GameError>;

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
        self.resolve_space(actor, to, events)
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

    pub(super) fn pay_debt(&mut self, actor: PlayerId, events: &mut Vec<GameEvent>) -> Outcome {
        let debt = self.check_debt(actor)?;
        self.pay(
            Account::Player(actor),
            account_of(debt.creditor),
            debt.amount,
        )?;
        self.phase = Phase::AwaitingEndTurn;
        events.push(GameEvent::ObligationPaid {
            player: actor,
            creditor: debt.creditor,
            amount: debt.amount,
        });
        Ok(())
    }

    /// Final failure: remaining cash goes to the creditor and the titles to the bank.
    pub(super) fn declare_bankruptcy(
        &mut self,
        actor: PlayerId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let debt = self.check_debt(actor)?;
        let remaining = self.balance(actor);
        if remaining >= debt.amount {
            return Err(RuleError::CanStillPay.into());
        }
        self.pay(Account::Player(actor), account_of(debt.creditor), remaining)?;
        for title in &mut self.titles {
            if title.owner == Some(actor) {
                title.owner = None;
            }
        }
        if let Some(player) = self.players.iter_mut().find(|player| player.id == actor) {
            player.bankrupt = true;
        }
        events.push(GameEvent::PlayerBankrupt { player: actor });
        self.drop_broken_offers(events);
        self.pass_turn(events);
        Ok(())
    }

    pub(super) fn end_turn(&mut self, actor: PlayerId, events: &mut Vec<GameEvent>) -> Outcome {
        self.check_turn(actor)?;
        if self.phase != Phase::AwaitingEndTurn {
            return Err(RuleError::WrongPhase.into());
        }
        self.pass_turn(events);
        Ok(())
    }

    pub(super) fn pay(&mut self, from: Account, to: Account, amount: Money) -> Outcome {
        Ok(self.ledger.apply(&[Transfer { from, to, amount }])?)
    }

    pub(super) fn set_owner(&mut self, property: PropertyId, owner: Option<PlayerId>) {
        if let Some(title) = self.titles.get_mut(property.index()) {
            title.owner = owner;
        }
    }

    pub(super) fn resolve_space(
        &mut self,
        actor: PlayerId,
        space: usize,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        self.phase = Phase::AwaitingEndTurn;
        if let Some(property) = self.content.board.property_at(space) {
            let amount = self.visit_price(property, self.last_dice);
            match self.title(property)?.owner {
                None => self.phase = Phase::AwaitingPurchase { property },
                Some(owner) if owner == actor => {}
                Some(owner) => {
                    self.charge(
                        actor,
                        Debt {
                            creditor: Some(owner),
                            amount,
                        },
                        events,
                    )?;
                }
            }
            return Ok(());
        }
        match self.content.board.spaces[space] {
            Space::Tax { amount, .. } => {
                self.charge(
                    actor,
                    Debt {
                        creditor: None,
                        amount,
                    },
                    events,
                )?;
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
        Ok(())
    }

    /// Collects at once when possible. Otherwise the player must raise money first.
    fn charge(&mut self, actor: PlayerId, debt: Debt, events: &mut Vec<GameEvent>) -> Outcome {
        self.phase = Phase::AwaitingPayment { debt };
        if self.balance(actor) >= debt.amount {
            return self.pay_debt(actor, events);
        }
        events.push(GameEvent::ObligationPending {
            player: actor,
            creditor: debt.creditor,
            amount: debt.amount,
        });
        Ok(())
    }

    fn pass_turn(&mut self, events: &mut Vec<GameEvent>) {
        let seats = self.players.len();
        let current = self
            .players
            .iter()
            .position(|player| player.id == self.turn)
            .unwrap_or(0);
        let next = (1..=seats)
            .map(|step| (current + step) % seats)
            .find(|&seat| !self.players[seat].bankrupt);
        let Some(next) = next else { return };
        self.turn = self.players[next].id;
        if self.players.iter().filter(|it| !it.bankrupt).count() == 1 {
            self.finish(self.turn, FinishReason::LastStanding, events);
            return;
        }
        if next <= current {
            self.round += 1;
            events.push(GameEvent::RoundStarted { round: self.round });
        }
        self.phase = Phase::AwaitingRoll;
        events.push(GameEvent::TurnStarted { player: self.turn });
    }

    pub(super) fn move_to(&mut self, actor: PlayerId, position: usize) {
        if let Some(player) = self.players.iter_mut().find(|player| player.id == actor) {
            player.position = position;
        }
    }

    fn check_turn(&self, actor: PlayerId) -> Result<(), RuleError> {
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

    fn check_debt(&self, actor: PlayerId) -> Result<Debt, RuleError> {
        self.check_turn(actor)?;
        match self.phase {
            Phase::AwaitingPayment { debt } => Ok(debt),
            _ => Err(RuleError::WrongPhase),
        }
    }
}

fn account_of(creditor: Option<PlayerId>) -> Account {
    creditor.map_or(Account::Bank, Account::Player)
}
