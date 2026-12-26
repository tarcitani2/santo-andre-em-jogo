//! The Christmas train: once in a match it goes around the board and leaves presents on it.
//!
//! What it carries comes from `data/cards/gift_train.json`. Like the holidays, whoever opens the
//! room says which day it is.

use sa_domain::{BasisPoints, Money, PropertyId};
use serde::{Deserialize, Serialize};

use crate::season::{Day, When};
use crate::{Content, WorksKind};

#[derive(Clone, Debug, PartialEq, Eq, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct GiftTrain {
    when: When,
    /// It comes at the start of one of these rounds, and nobody knows which.
    pub first_round: u32,
    pub last_round: u32,
    /// How many rounds the presents stay on the board.
    pub rounds: u32,
    pub per_player: u8,
    /// For whoever got nothing when it comes back.
    pub consolation: Money,
    pub gifts: Vec<PackedGift>,
    pub golden: GoldenGift,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize)]
pub struct PackedGift {
    /// How often it comes, compared with the others.
    pub weight: u32,
    #[serde(flatten)]
    pub gift: Gift,
}

/// `otherwise` is the money for whoever has no use for the present.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum Gift {
    Cash {
        amount: Money,
    },
    /// One more level on a street of the player, without permit or cost.
    Works {
        otherwise: Money,
    },
    /// The bank pays the next rents. The owners get them all the same.
    Rents {
        visits: u8,
    },
    /// Goes to the hand, in secret.
    Card {
        otherwise: Money,
    },
    Coal {
        amount: Money,
    },
    /// The only one that shows on the outside: a street that nobody has.
    Golden,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct GoldenGift {
    /// Which part of the free streets may come, from the cheapest up.
    pub cheapest: BasisPoints,
    pub otherwise: Money,
}

/// What came out of the box, for the whole table to see.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum OpenedGift {
    Cash {
        amount: Money,
    },
    Works {
        property: PropertyId,
        kind: WorksKind,
        level: u8,
    },
    Rents {
        visits: u8,
    },
    Card,
    Coal {
        amount: Money,
    },
    Street {
        property: PropertyId,
    },
}

impl Content {
    /// The train runs in the matches of this content.
    #[must_use]
    pub fn with_train(mut self) -> Self {
        self.train_runs = true;
        self
    }

    #[must_use]
    pub fn train_runs_on(&self, today: Day) -> bool {
        self.gift_train.when.includes(today)
    }
}

pub(crate) fn check_train(train: &GiftTrain) -> Result<(), String> {
    let is_empty = train.gifts.iter().all(|it| it.weight == 0);
    let is_golden = |it: &PackedGift| it.gift == Gift::Golden;
    if is_empty || train.gifts.iter().any(is_golden) || train.per_player == 0 {
        return Err("the train has nothing to give".into());
    }
    if train.first_round < 2 || train.first_round > train.last_round || train.rounds == 0 {
        return Err("the train never comes".into());
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn it_runs_from_advent_to_epiphany() {
        let content = Content::embedded().unwrap();
        let day = |year, month, day| Day { year, month, day };
        for today in [day(2026, 12, 1), day(2026, 12, 26), day(2027, 1, 6)] {
            assert!(content.train_runs_on(today), "{today:?}");
        }
        for today in [day(2026, 11, 30), day(2027, 1, 7), day(2027, 6, 24)] {
            assert!(!content.train_runs_on(today), "{today:?}");
        }
        assert!(!content.train_runs, "only the calendar turns it on");
    }
}
