use sa_domain::{BasisPoints, Money};
use serde::{Deserialize, Serialize};

use crate::Goals;

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum WorksKind {
    Residential,
    Commercial,
    Industrial,
    Entertainment,
}

impl WorksKind {
    pub const ALL: [Self; 4] = [
        Self::Residential,
        Self::Commercial,
        Self::Industrial,
        Self::Entertainment,
    ];
}

/// What each level of a building changes.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct WorksEffect {
    /// Added to the rent of the street.
    pub rent: BasisPoints,
    /// Added to the quote of the street.
    pub quote: BasisPoints,
    /// Added to the quote of the other streets of the neighbourhood.
    pub neighbors: BasisPoints,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct WorksRules {
    pub max_level: u8,
    /// Price of each level, as a share of the reference price.
    pub cost: BasisPoints,
    /// Share of the price that the bank pays back for a level.
    pub resale: BasisPoints,
    pub residential: WorksEffect,
    pub commercial: WorksEffect,
    pub industrial: WorksEffect,
    pub entertainment: WorksEffect,
}

impl WorksRules {
    #[must_use]
    pub const fn effect(&self, kind: WorksKind) -> WorksEffect {
        match kind {
            WorksKind::Residential => self.residential,
            WorksKind::Commercial => self.commercial,
            WorksKind::Industrial => self.industrial,
            WorksKind::Entertainment => self.entertainment,
        }
    }
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CreditRules {
    /// Share of the net worth that the bank lends, minus what the person already owes.
    pub limit: BasisPoints,
    /// Basic rate of the city when the match starts, charged per installment.
    pub interest: BasisPoints,
    pub max_interest: BasisPoints,
    /// Added to the rate of a person for each installment that person could not pay on time.
    pub late_surcharge: BasisPoints,
    pub min_installments: u8,
    pub max_installments: u8,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct JailRules {
    pub bail: Money,
    /// Attempts to leave with the dice before the bail is charged.
    pub turns: u8,
}

/// So that nobody holds the table with proposals. The turn of anybody renews the allowance.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct TalksRules {
    /// Offers, notices of sale, loans, permits and requests for installments of one player.
    pub per_turn: u8,
    /// How many times an offer may change before it can only be accepted or refused.
    pub counters: u32,
    /// The dice wait for each one.
    pub disputes_per_turn: u8,
}

/// Tunable numbers. Loaded from `data/economy/rules.json`.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Rules {
    /// True while the design document still lists these values as open.
    pub provisional: bool,
    pub starting_cash: Money,
    pub salary: Money,
    /// Rent of a street without works, as a share of its quote.
    pub rent_rate: BasisPoints,
    /// Added to every quote at the end of each round, over the reference price.
    pub inflation_per_round: BasisPoints,
    pub works: WorksRules,
    pub credit: CreditRules,
    pub jail: JailRules,
    /// Most of the rent of a property that its owner may promise to others.
    pub max_shares: BasisPoints,
    /// What the bank gives for a property, as a share of its quote, from whoever sells it or from
    /// whoever went bankrupt.
    pub bank_purchase: BasisPoints,
    /// Cards a player may keep. One more has to be discarded at once.
    pub hand_limit: u8,
    pub intervention_window_ms: u64,
    /// What is left, at least, after each cover.
    pub answer_window_ms: u64,
    /// How much all the covers together may add to one window.
    pub max_extension_ms: u64,
    /// Time to block a sabotage.
    pub reaction_window_ms: u64,
    pub talks: TalksRules,
    /// Goals of a new room, until the host chooses others.
    pub default_goals: Goals,
}
