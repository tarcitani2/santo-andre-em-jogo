//! Vocabulary shared by every rule crate. No I/O, no engine, no clock access.

mod clock;
mod codes;
mod dice;
mod ids;
mod money;

pub use clock::LogicalTime;
pub use dice::{Dice, GameRng};
pub use ids::{NegotiationId, OfferId, PlayerId, PropertyId};
pub use money::{BasisPoints, Money, MoneyError};
