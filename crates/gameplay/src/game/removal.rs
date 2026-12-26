//! Leaving the match by the vote of the table. It is not a bankruptcy: nobody profits from it.

use sa_domain::PlayerId;
use sa_economy::Account;

use super::{Claim, Game, Phase};
use crate::{FinishReason, GameError, GameEvent, RuleError};

impl Game {
    /// Ends the turn of somebody who does not decide. Nothing is lost: a purchase goes back to the
    /// bank and an obligation waits for the next turn. The room decides when this may happen.
    pub fn skip_turn(&mut self) -> Result<Vec<GameEvent>, GameError> {
        if self.is_finished() {
            return Err(RuleError::MatchFinished.into());
        }
        if self.is_under_attack() {
            return Err(RuleError::WindowOpen.into());
        }
        let mut next = self.clone();
        let player = next.turn;
        let mut events = vec![GameEvent::TurnSkipped { player }];
        if let Phase::AwaitingFare { property } = next.phase {
            // Taking long is not a way of not paying.
            next.roll_fare(property, &mut events)?;
        }
        if let Phase::AwaitingPayment { mut debt } = next.phase {
            debt.proposed_installments = None;
            next.claims.push_front(Claim {
                debtor: player,
                debt,
            });
        }
        next.discard_excess(player)?;
        next.pass_turn(&mut events)?;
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
