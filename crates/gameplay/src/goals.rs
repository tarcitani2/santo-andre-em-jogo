use sa_domain::{LogicalTime, Money, PlayerId};
use serde::{Deserialize, Serialize};

use crate::{Content, RuleError};

const MINUTE_MS: u64 = 60_000;
const TIME_LIMIT: std::ops::RangeInclusive<u64> = 5 * MINUTE_MS..=180 * MINUTE_MS;

/// Ways to win besides being the last one standing, which always counts.
/// The first condition met ends the match.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Goals {
    /// Match time after which the wealthiest player wins. Pauses do not consume it.
    pub time_limit_ms: Option<u64>,
    /// The first player worth this much wins.
    pub net_worth: Option<Money>,
    /// The first player to own this many whole neighbourhoods wins.
    pub neighborhoods: Option<u8>,
}

impl Goals {
    /// Refuses goals that nobody could reach or that would end the match at once.
    pub fn check(&self, content: &Content) -> Result<(), RuleError> {
        let time = self
            .time_limit_ms
            .is_none_or(|limit| TIME_LIMIT.contains(&limit));
        let worth = self
            .net_worth
            .is_none_or(|goal| goal > content.rules.starting_cash);
        let neighborhoods = self
            .neighborhoods
            .is_none_or(|goal| goal > 0 && usize::from(goal) <= content.board.neighborhoods.len());
        if time && worth && neighborhoods {
            Ok(())
        } else {
            Err(RuleError::InvalidGoals)
        }
    }

    pub(crate) fn deadline(&self) -> Option<LogicalTime> {
        self.time_limit_ms.map(LogicalTime)
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FinishReason {
    LastStanding,
    TimeUp,
    NetWorth,
    Neighborhoods,
}

/// Final result of one player. Net worth is private until this moment.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Standing {
    pub player: PlayerId,
    pub net_worth: Money,
    pub streets: u8,
    /// Left before the end, by bankruptcy or by vote.
    pub bankrupt: bool,
}
