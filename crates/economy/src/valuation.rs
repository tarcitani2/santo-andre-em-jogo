use sa_domain::{BasisPoints, Money, MoneyError};

/// Public reference value: adjustments are summed over the base and rounded once.
pub fn quote(reference: Money, adjustments: &[BasisPoints]) -> Result<Money, MoneyError> {
    let total = adjustments
        .iter()
        .try_fold(10_000_i32, |sum, adjustment| sum.checked_add(adjustment.0))
        .ok_or(MoneyError::OutOfRange)?;
    reference.scale(BasisPoints(total))
}

/// Obligation created by a valid visit.
pub fn rent(quote: Money, rate: BasisPoints) -> Result<Money, MoneyError> {
    quote.scale(rate)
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
            quote(reference, &[works, neighbourhood, crisis])
                .unwrap()
                .to_string(),
            "R$ 321.000,00"
        );
        assert_eq!(
            quote(reference, &[works, neighbourhood])
                .unwrap()
                .to_string(),
            "R$ 345.000,00"
        );
    }
}
