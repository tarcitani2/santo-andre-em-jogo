//! Prison: who is inside, for how long and the ways out.

use sa_domain::{Money, PlayerId};
use sa_economy::Account;

use super::{Debt, Game, Outcome};
use crate::{GameEvent, ReleaseReason, RuleError};

impl Game {
    #[must_use]
    pub fn bail(&self) -> Money {
        self.content.rules.jail.bail
    }

    /// Straight there, without passing the start.
    pub(super) fn send_to_jail(
        &mut self,
        player: PlayerId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        self.move_to(player, self.content.board.jail());
        self.player_mut(player)?.jailed = Some(self.content.rules.jail.turns);
        events.push(GameEvent::SentToJail { player });
        Ok(())
    }

    /// Anyone may pay, from inside or outside.
    pub(super) fn pay_bail(
        &mut self,
        actor: PlayerId,
        player: PlayerId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        if self.player(player)?.jailed.is_none() {
            return Err(RuleError::NotJailed.into());
        }
        self.pay(Account::Player(actor), Account::Bank, self.bail())?;
        self.release(player, Some(actor), ReleaseReason::Bail, events)
    }

    /// One failed attempt to leave with the dice. At the last one the bail becomes an
    /// obligation and the player leaves anyway.
    pub(super) fn serve_turn(&mut self, player: PlayerId, events: &mut Vec<GameEvent>) -> Outcome {
        let left = self.player(player)?.jailed.unwrap_or_default();
        if left > 1 {
            self.player_mut(player)?.jailed = Some(left - 1);
            return Ok(());
        }
        let bail = Debt {
            amount: self.bail(),
            ..Debt::default()
        };
        self.charge(player, bail);
        self.release(player, None, ReleaseReason::Time, events)
    }

    pub(super) fn release(
        &mut self,
        player: PlayerId,
        paid_by: Option<PlayerId>,
        reason: ReleaseReason,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        self.player_mut(player)?.jailed = None;
        events.push(GameEvent::ReleasedFromJail {
            player,
            paid_by,
            reason,
        });
        Ok(())
    }

    /// Prisoners receive rent, but do not buy, sell or build.
    pub(super) fn check_free(&self, player: PlayerId) -> Result<(), RuleError> {
        if self.player(player)?.jailed.is_some() {
            Err(RuleError::Jailed)
        } else {
            Ok(())
        }
    }
}
