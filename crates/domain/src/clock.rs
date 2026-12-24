use serde::{Deserialize, Serialize};

/// Milliseconds of match time. It is supplied by the caller and stops during pauses.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize,
)]
#[serde(transparent)]
pub struct LogicalTime(pub u64);

impl LogicalTime {
    #[must_use]
    pub const fn plus(self, millis: u64) -> Self {
        Self(self.0.saturating_add(millis))
    }

    /// Time left until `deadline`, or zero when it has passed.
    #[must_use]
    pub const fn millis_until(self, deadline: Self) -> u64 {
        deadline.0.saturating_sub(self.0)
    }
}
