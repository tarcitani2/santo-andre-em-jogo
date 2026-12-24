//! Net worth, goals and the end of the match.

use std::cmp::Reverse;

use sa_domain::{LogicalTime, Money, PlayerId, PropertyId};

use super::{Game, Phase};
use crate::{FinishReason, GameEvent, Standing};

impl Game {
    /// Cash plus the quotes of the titles, minus what is already due. As private as the balance.
    #[must_use]
    pub fn net_worth(&self, player: PlayerId) -> Money {
        let assets = self
            .titles
            .iter()
            .filter(|title| title.owner == Some(player))
            .try_fold(self.balance(player), |total, title| {
                total.checked_add(title.quote)
            })
            .unwrap_or(Money::MAX);
        let due = match self.phase {
            Phase::AwaitingPayment { debt } if self.turn == player => debt.amount,
            _ => Money::ZERO,
        };
        assets.checked_sub(due).unwrap_or(Money::ZERO)
    }

    /// How many neighbourhoods belong entirely to this player. Titles are public, so this is too.
    #[must_use]
    pub fn whole_neighborhoods(&self, player: PlayerId) -> u8 {
        let owns_all = |id: &str| {
            let mut streets = self.titles.iter().enumerate().filter(|(index, _)| {
                u8::try_from(*index)
                    .is_ok_and(|index| self.board.neighborhood_of(PropertyId(index)) == Some(id))
            });
            streets.all(|(_, title)| title.owner == Some(player))
        };
        let whole = self
            .board
            .neighborhoods
            .iter()
            .filter(|it| owns_all(&it.id));
        u8::try_from(whole.count()).unwrap_or(u8::MAX)
    }

    /// Ends the match as soon as somebody meets one of the goals.
    pub(super) fn settle_goals(&mut self, events: &mut Vec<GameEvent>) {
        if self.is_finished() {
            return;
        }
        let ranking = self.ranking();
        let active = || ranking.iter().filter(|item| !item.bankrupt);
        let by_neighborhoods = self
            .goals
            .neighborhoods
            .and_then(|goal| active().find(|item| self.whole_neighborhoods(item.player) >= goal));
        let by_worth = self
            .goals
            .net_worth
            .and_then(|goal| active().find(|item| item.net_worth >= goal));
        if let Some(winner) = by_neighborhoods {
            self.finish(winner.player, FinishReason::Neighborhoods, events);
        } else if let Some(winner) = by_worth {
            self.finish(winner.player, FinishReason::NetWorth, events);
        }
    }

    /// Negotiations without a confirmed deal are worth nothing when the time is up.
    pub(super) fn settle_time(&mut self, now: LogicalTime, events: &mut Vec<GameEvent>) {
        let is_over = self.goals.deadline().is_some_and(|limit| now >= limit);
        if is_over
            && !self.is_finished()
            && let Some(winner) = self.ranking().first()
        {
            self.finish(winner.player, FinishReason::TimeUp, events);
        }
    }

    pub(super) fn finish(
        &mut self,
        winner: PlayerId,
        reason: FinishReason,
        events: &mut Vec<GameEvent>,
    ) {
        // Before the phase changes, because a pending debt still counts against its owner.
        let standings = self.ranking();
        self.phase = Phase::Finished { winner };
        self.negotiations.clear();
        events.push(GameEvent::MatchFinished {
            winner,
            reason,
            standings,
        });
    }

    /// Wealthiest first, bankrupt players last. Provisional tie-break: more streets, and then
    /// whoever plays later, because they had fewer turns.
    fn ranking(&self) -> Vec<Standing> {
        let mut ranking: Vec<Standing> = self
            .players
            .iter()
            .rev()
            .map(|player| {
                let streets = self
                    .titles
                    .iter()
                    .filter(|title| title.owner == Some(player.id));
                Standing {
                    player: player.id,
                    net_worth: self.net_worth(player.id),
                    streets: u8::try_from(streets.count()).unwrap_or(u8::MAX),
                    bankrupt: player.bankrupt,
                }
            })
            .collect();
        // A stable sort keeps the reversed seat order among equals.
        ranking.sort_by_key(|item| (item.bankrupt, Reverse((item.net_worth, item.streets))));
        ranking
    }
}
