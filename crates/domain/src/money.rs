use std::fmt;

use serde::{Deserialize, Serialize};

const CENTS_PER_REAL: i64 = 100;
const BASIS_POINTS_PER_UNIT: i128 = 10_000;

/// A non-negative amount in whole cents.
///
/// Negative or oversized values cannot be built, not even by deserializing a
/// network message. Debts are explicit obligations, never negative balances.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize,
)]
#[serde(try_from = "i64", into = "i64")]
pub struct Money(i64);

/// A signed percentage. One basis point is 0.01%.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(transparent)]
pub struct BasisPoints(pub i32);

crate::error_codes! {
    pub enum MoneyError {
        OutOfRange => "money_out_of_range",
        Insufficient => "insufficient_funds",
    }
}

impl Money {
    pub const ZERO: Self = Self(0);
    /// R$ 1 trillion. Far above any match, and exact even in an IEEE double.
    pub const MAX: Self = Self(100_000_000_000_000);

    pub const fn from_cents(cents: i64) -> Result<Self, MoneyError> {
        if cents < 0 || cents > Self::MAX.0 {
            return Err(MoneyError::OutOfRange);
        }
        Ok(Self(cents))
    }

    #[must_use]
    pub const fn cents(self) -> i64 {
        self.0
    }

    #[must_use]
    pub const fn is_zero(self) -> bool {
        self.0 == 0
    }

    pub const fn checked_add(self, other: Self) -> Result<Self, MoneyError> {
        // Both operands are at most MAX, so the sum cannot overflow i64.
        Self::from_cents(self.0 + other.0)
    }

    pub const fn checked_sub(self, other: Self) -> Result<Self, MoneyError> {
        if other.0 > self.0 {
            return Err(MoneyError::Insufficient);
        }
        Ok(Self(self.0 - other.0))
    }

    /// Multiplies by a percentage, rounding once, half a cent up.
    pub fn scale(self, rate: BasisPoints) -> Result<Self, MoneyError> {
        self.scale_all(&[rate])
    }

    /// Multiplies by several percentages and only then rounds, once, half a cent up.
    pub fn scale_all(self, rates: &[BasisPoints]) -> Result<Self, MoneyError> {
        let (mut scaled, mut unit) = (i128::from(self.0), 1_i128);
        for rate in rates {
            scaled = scaled
                .checked_mul(i128::from(rate.0))
                .ok_or(MoneyError::OutOfRange)?;
            unit = unit
                .checked_mul(BASIS_POINTS_PER_UNIT)
                .ok_or(MoneyError::OutOfRange)?;
        }
        let rounded = scaled
            .checked_add(unit / 2)
            .ok_or(MoneyError::OutOfRange)?
            .div_euclid(unit);
        i64::try_from(rounded)
            .map_err(|_| MoneyError::OutOfRange)
            .and_then(Self::from_cents)
    }

    pub fn times(self, count: u32) -> Result<Self, MoneyError> {
        self.0
            .checked_mul(i64::from(count))
            .ok_or(MoneyError::OutOfRange)
            .and_then(Self::from_cents)
    }

    /// Size of each of `parts` equal payments, rounded up so that they cover everything.
    #[must_use]
    pub fn split(self, parts: u8) -> Self {
        let parts = i64::from(parts.max(1));
        Self((self.0 + parts - 1) / parts)
    }

    /// Largest multiple of `step` cents that fits.
    #[must_use]
    pub fn round_down(self, step: i64) -> Self {
        Self(self.0 - self.0 % step.max(1))
    }

    /// Short Brazilian form for tight spaces, such as `R$ 2,5 mi`. Truncates, never rounds up.
    #[must_use]
    pub fn short(self) -> String {
        let reais = self.0 / CENTS_PER_REAL;
        let (unit, suffix) = match reais {
            1_000_000_000.. => (1_000_000_000, " bi"),
            1_000_000.. => (1_000_000, " mi"),
            1_000.. => (1_000, " mil"),
            _ => return self.to_string(),
        };
        let hundredths = reais % unit * 100 / unit;
        let decimals = match hundredths {
            0 => String::new(),
            n if n % 10 == 0 => format!(",{}", n / 10),
            n => format!(",{n:02}"),
        };
        format!("R$ {}{decimals}{suffix}", reais / unit)
    }
}

impl TryFrom<i64> for Money {
    type Error = MoneyError;
    fn try_from(cents: i64) -> Result<Self, Self::Error> {
        Self::from_cents(cents)
    }
}

impl From<Money> for i64 {
    fn from(money: Money) -> Self {
        money.0
    }
}

/// Exact Brazilian form, such as `R$ 1.250.000,05`.
impl fmt::Display for Money {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let digits = (self.0 / CENTS_PER_REAL).to_string();
        let mut grouped = String::with_capacity(digits.len() + digits.len() / 3);
        for (index, digit) in digits.chars().enumerate() {
            if index > 0 && (digits.len() - index).is_multiple_of(3) {
                grouped.push('.');
            }
            grouped.push(digit);
        }
        write!(f, "R$ {grouped},{:02}", self.0 % CENTS_PER_REAL)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn money(cents: i64) -> Money {
        Money::from_cents(cents).unwrap()
    }

    #[test]
    fn rejects_values_outside_the_range() {
        assert_eq!(Money::from_cents(-1), Err(MoneyError::OutOfRange));
        assert_eq!(Money::from_cents(i64::MAX), Err(MoneyError::OutOfRange));
        assert_eq!(
            Money::MAX.checked_add(money(1)),
            Err(MoneyError::OutOfRange)
        );
        assert_eq!(
            money(1).checked_sub(money(2)),
            Err(MoneyError::Insufficient)
        );
    }

    #[test]
    fn scaling_rounds_half_a_cent_up_once() {
        assert_eq!(money(1).scale(BasisPoints(5_000)), Ok(money(1)));
        assert_eq!(money(1).scale(BasisPoints(4_999)), Ok(money(0)));
        assert_eq!(money(333).scale(BasisPoints(1_000)), Ok(money(33)));
        assert_eq!(Money::MAX.scale(BasisPoints(10_000)), Ok(Money::MAX));
        assert_eq!(
            Money::MAX.scale(BasisPoints(10_001)),
            Err(MoneyError::OutOfRange)
        );
        assert_eq!(money(100).scale(BasisPoints(-1)), Ok(Money::ZERO));
        assert_eq!(
            money(100).scale(BasisPoints(-100)),
            Err(MoneyError::OutOfRange)
        );
    }

    #[test]
    fn several_percentages_round_only_at_the_end() {
        let half = BasisPoints(5_000);
        // Rounding at each step would give 1 -> 1 -> 1.
        assert_eq!(money(1).scale_all(&[half, half]), Ok(money(0)));
        assert_eq!(money(2).scale_all(&[half, half]), Ok(money(1)));
        assert_eq!(money(7).scale_all(&[]), Ok(money(7)));
        let absurd = [BasisPoints(i32::MAX); 6];
        assert_eq!(Money::MAX.scale_all(&absurd), Err(MoneyError::OutOfRange));
    }

    #[test]
    fn multiplying_stays_in_range() {
        assert_eq!(money(5).times(3), Ok(money(15)));
        assert_eq!(money(5).times(0), Ok(Money::ZERO));
        assert_eq!(Money::MAX.times(2), Err(MoneyError::OutOfRange));
        assert_eq!(Money::MAX.times(u32::MAX), Err(MoneyError::OutOfRange));
        assert_eq!(money(100).split(3), money(34));
        assert_eq!(money(99).split(3), money(33));
        assert_eq!(money(5).split(0), money(5));
        assert_eq!(money(199).round_down(100), money(100));
        assert_eq!(money(99).round_down(100), Money::ZERO);
    }

    #[test]
    fn formats_in_brazilian_style() {
        assert_eq!(money(125_000_005).to_string(), "R$ 1.250.000,05");
        assert_eq!(money(99_999).to_string(), "R$ 999,99");
        assert_eq!(money(250_000_000).short(), "R$ 2,5 mi");
        assert_eq!(money(125_999_999).short(), "R$ 1,25 mi");
        assert_eq!(money(32_100_000).short(), "R$ 321 mil");
        assert_eq!(money(100_500_000).short(), "R$ 1 mi");
        assert_eq!(money(101_000_000).short(), "R$ 1,01 mi");
        assert_eq!(money(5_000).short(), "R$ 50,00");
    }
}
