use sa_domain::{BasisPoints, Money, MoneyError};

const WHOLE: BasisPoints = BasisPoints(10_000);

/// 100% plus every adjustment. Never below zero: nothing is worth less than nothing.
#[must_use]
pub fn factor(adjustments: impl IntoIterator<Item = BasisPoints>) -> BasisPoints {
    let sum = |total: i32, it: BasisPoints| total.saturating_add(it.0);
    BasisPoints(adjustments.into_iter().fold(WHOLE.0, sum).max(0))
}

/// Public reference value: adjustments are summed over the base and rounded once.
pub fn quote(
    reference: Money,
    adjustments: impl IntoIterator<Item = BasisPoints>,
) -> Result<Money, MoneyError> {
    reference.scale(factor(adjustments))
}

/// Obligation created by a valid visit: the quote times each factor, rounded once.
pub fn rent(quote: Money, factors: &[BasisPoints]) -> Result<Money, MoneyError> {
    quote.scale_all(factors)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn matches_the_worked_example_of_the_design_document() {
        let reference = Money::from_cents(30_000_000).unwrap();
        let (works, neighbourhood, crisis) =
            (BasisPoints(1_000), BasisPoints(500), BasisPoints(-800));
        assert_eq!(
            quote(reference, [works, neighbourhood, crisis])
                .unwrap()
                .to_string(),
            "R$ 321.000,00"
        );
        assert_eq!(
            quote(reference, [works, neighbourhood])
                .unwrap()
                .to_string(),
            "R$ 345.000,00"
        );
    }

    #[test]
    fn crises_never_make_a_value_negative() {
        let reference = Money::from_cents(100).unwrap();
        let ruin = [BasisPoints(-8_000), BasisPoints(-8_000)];
        assert_eq!(quote(reference, ruin), Ok(Money::ZERO));
        assert_eq!(factor([BasisPoints(i32::MIN), BasisPoints(-1)]).0, 0);
    }

    #[test]
    fn rent_multiplies_the_factors_and_rounds_once() {
        let quote = Money::from_cents(333).unwrap();
        let factors = [BasisPoints(3_000), factor([BasisPoints(5_000)])];
        // 333 x 30% x 150% = 149.85
        assert_eq!(rent(quote, &factors), Money::from_cents(150));
    }
}
