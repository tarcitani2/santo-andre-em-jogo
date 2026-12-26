use sa_domain::{BasisPoints, LoanId, Money, MoneyError, PlayerId, PropertyId};

/// Money owed under fixed conditions. The balance is exact: the last installment takes
/// whatever the rounding left.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Loan {
    pub id: LoanId,
    /// Absent when the bank lent the money or took the credit over.
    pub lender: Option<PlayerId>,
    pub borrower: PlayerId,
    pub installment: Money,
    pub balance: Money,
    pub collateral: Option<PropertyId>,
    /// Paying it on time is good for the name of the borrower at the bank.
    pub builds_name: bool,
}

impl Loan {
    #[must_use]
    pub fn next_installment(&self) -> Money {
        self.installment.min(self.balance)
    }

    /// How many installments are left.
    #[must_use]
    pub fn remaining(&self) -> u32 {
        let each = self.installment.cents().max(1);
        u32::try_from((self.balance.cents() + each - 1) / each).unwrap_or(u32::MAX)
    }

    /// What the next `count` installments cost together. Never more than what is owed.
    pub fn cost_of(&self, count: u8) -> Result<Money, MoneyError> {
        Ok(self.installment.times(u32::from(count))?.min(self.balance))
    }

    pub fn reduce(&mut self, amount: Money) {
        self.balance = self.balance.checked_sub(amount).unwrap_or(Money::ZERO);
    }
}

/// Everything a bank loan costs: simple interest over the principal, once per installment.
pub fn with_interest(
    principal: Money,
    rate: BasisPoints,
    installments: u8,
) -> Result<Money, MoneyError> {
    let interest = BasisPoints(rate.0.saturating_mul(i32::from(installments)));
    principal.checked_add(principal.scale(interest)?)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn money(cents: i64) -> Money {
        Money::from_cents(cents).unwrap()
    }

    #[test]
    fn installments_add_up_to_the_exact_balance() {
        let total = with_interest(money(100), BasisPoints(0), 3).unwrap();
        let mut loan = Loan {
            id: LoanId(1),
            lender: None,
            borrower: PlayerId(0),
            installment: total.split(3),
            balance: total,
            collateral: None,
            builds_name: false,
        };
        let costs = [1, 2, 3, 9].map(|count| loan.cost_of(count).unwrap().cents());
        assert_eq!(costs, [34, 68, 100, 100]);
        let mut paid = Vec::new();
        while !loan.balance.is_zero() {
            assert_eq!(loan.remaining() as usize, 3 - paid.len());
            let amount = loan.next_installment();
            loan.reduce(amount);
            paid.push(amount.cents());
        }
        assert_eq!(paid, [34, 34, 32]);
    }

    #[test]
    fn interest_is_simple() {
        let total = with_interest(money(1_000), BasisPoints(200), 5);
        assert_eq!(total, Ok(money(1_100)));
    }
}
