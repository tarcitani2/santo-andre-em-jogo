use sa_domain::{BasisPoints, Money};
use serde::{Deserialize, Serialize};

use crate::Goals;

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
    pub intervention_window_ms: u64,
    /// Goals of a new room, until the host chooses others.
    pub default_goals: Goals,
}
