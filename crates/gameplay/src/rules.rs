use sa_domain::{BasisPoints, Money};
use serde::{Deserialize, Serialize};

/// Tunable numbers. Loaded from `data/economy/`.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Rules {
    /// True while the design document still lists these values as open.
    pub provisional: bool,
    pub starting_cash: Money,
    pub salary: Money,
    pub rent_rate: BasisPoints,
    pub intervention_window_ms: u64,
}
