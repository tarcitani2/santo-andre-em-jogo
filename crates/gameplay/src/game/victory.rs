//! Net worth, goals and the end of the match.

use std::cmp::Reverse;

use sa_domain::{LogicalTime, Money, PlayerId};

use super::{Game, Phase};
use crate::{FinishReason, GameEvent, Standing};

impl Game {
    /// Cash, quotes and credits minus everything owed. As private as the balance.
    #[must_use]
    pub fn net_worth(&self, player: PlayerId) -> Money {
        let assets = self
            .property_ids()
            .zip(&self.titles)
            .filter(|(_, title)| title.owner == Some(player))
            .map(|(id, _)| self.quote(id))
            .chain([self.balance(player), self.owed_to(player)]);
        // Installments already count in the balance of their loans.
        let due = match self.phase {
            Phase::AwaitingPayment { debt } if self.turn == player => Some(debt),
            _ => None,
        };
        let waiting = self.claims.iter().filter(|claim| claim.debtor == player);
        let debts = waiting
            .map(|claim| claim.debt)
            .chain(due)
            .filter(|debt| debt.loan.is_none())
            .map(|debt| debt.amount)
            .chain([self.owed_by(player)]);
        total(assets).checked_sub(total(debts)).unwrap_or_default()
    }

    /// How many neighbourhoods belong entirely to this player. Titles are public, so this is too.
    #[must_use]
    pub fn whole_neighborhoods(&self, player: PlayerId) -> u8 {
        let board = &self.content.board;
        let whole = (0..board.neighborhoods.len()).filter(|&index| {
            let mut streets = board.streets_of(index).iter();
            streets.all(|&id| {
                self.title(id)
                    .is_ok_and(|title| title.owner == Some(player))
            })
        });
        u8::try_from(whole.count()).unwrap_or(u8::MAX)
    }

    /// Ends the match as soon as somebody meets one of the goals.
    pub(super) fn settle_goals(&mut self, events: &mut Vec<GameEvent>) {
        let has_goals = self.goals.neighborhoods.is_some() || self.goals.net_worth.is_some();
        if self.is_finished() || !has_goals {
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
        self.listings.clear();
        self.loan_proposals.clear();
        self.permit_requests.clear();
        self.attack = None;
        self.active_events.clear();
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

pub(super) fn total(amounts: impl Iterator<Item = Money>) -> Money {
    let sum = |sum: Money, amount| sum.checked_add(amount).unwrap_or(Money::MAX);
    amounts.fold(Money::ZERO, sum)
}
