//! Leaving the match by the vote of the table. It is not a bankruptcy: nobody profits from it.

use sa_domain::{LogicalTime, PlayerId};
use sa_economy::Account;

use super::{Game, Phase};
use crate::{FinishReason, GameError, GameEvent, RuleError};

/// How long a debtor forced by the table has to sell properties or declare bankruptcy.
pub const FORCED_DEBT_MS: u64 = 60_000;

impl Game {
    /// Ends the turn of somebody who does not decide. Nothing is lost on a purchase, which goes
    /// back to the bank. A pending debt is never skipped: if cash covers it, it is paid; if the
    /// debtor cannot raise enough from the bank, bankruptcy happens immediately; otherwise the
    /// debtor gets [`FORCED_DEBT_MS`] to sell properties or declare bankruptcy.
    pub fn skip_turn(&mut self, now: LogicalTime) -> Result<Vec<GameEvent>, GameError> {
        if self.is_finished() {
            return Err(RuleError::MatchFinished.into());
        }
        if self.is_under_attack() {
            return Err(RuleError::WindowOpen.into());
        }
        if self.debt_deadline.is_some() {
            return Err(RuleError::WrongPhase.into());
        }
        let mut next = self.clone();
        let player = next.turn;
        let mut events = Vec::new();
        if let Phase::AwaitingFare { property } = next.phase {
            // Taking long is not a way of not paying.
            next.roll_fare(property, &mut events)?;
        }
        let mut forced = false;
        while let Phase::AwaitingPayment { mut debt } = next.phase {
            if next.turn != player || next.is_finished() {
                break;
            }
            if next.balance(player) >= debt.amount {
                next.pay_debt(player, &mut events)?;
                continue;
            }
            if next.max_bank_liquidation(player)? < debt.amount {
                next.declare_bankruptcy(player, &mut events)?;
                continue;
            }
            debt.proposed_installments = None;
            next.phase = Phase::AwaitingPayment { debt };
            next.debt_deadline = Some(now.plus(FORCED_DEBT_MS));
            events.push(GameEvent::DebtForced {
                player,
                creditor: debt.creditor,
                amount: debt.amount,
            });
            forced = true;
            break;
        }
        if !forced && next.turn == player && !next.is_finished() {
            events.insert(0, GameEvent::TurnSkipped { player });
            next.discard_excess(player)?;
            next.pass_turn(&mut events)?;
        }
        next.drop_broken_offers(&mut events);
        next.settle_goals(&mut events);
        *self = next;
        Ok(events)
    }

    /// Takes an absent player out. Cash and titles go to the bank and the debts are cancelled.
    /// The room decides when this may happen.
    pub fn remove_player(&mut self, player: PlayerId) -> Result<Vec<GameEvent>, GameError> {
        if self.is_finished() {
            return Err(RuleError::MatchFinished.into());
        }
        if !self.is_active(player) {
            return Err(RuleError::OutOfMatch.into());
        }
        let mut next = self.clone();
        let mut events = vec![GameEvent::PlayerRemoved { player }];
        let cash = next.balance(player);
        next.pay(Account::Player(player), Account::Bank, cash)?;
        let leaving = next.player_mut(player)?;
        leaving.is_out = true;
        leaving.was_removed = true;
        next.clear_estate(player);
        if next.turn == player {
            next.pass_turn(&mut events)?;
        } else if next.active_count() == 1 {
            next.finish(next.turn, FinishReason::LastStanding, &mut events);
        }
        next.drop_broken_offers(&mut events);
        next.settle_goals(&mut events);
        *self = next;
        Ok(events)
    }
}
