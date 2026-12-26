use std::collections::BTreeMap;

use sa_domain::{Money, MoneyError, PlayerId};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Account {
    /// Unlimited source and sink of money.
    Bank,
    Player(PlayerId),
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Transfer {
    pub from: Account,
    pub to: Account,
    pub amount: Money,
}

/// Player balances plus the bank's net position. Money is never created or lost:
/// the balances and the bank position always add up to zero.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Ledger {
    balances: BTreeMap<PlayerId, Money>,
    bank_cents: i64,
}

impl Ledger {
    pub fn open(
        players: impl IntoIterator<Item = PlayerId>,
        starting_cash: Money,
    ) -> Result<Self, MoneyError> {
        let mut ledger = Self {
            balances: BTreeMap::new(),
            bank_cents: 0,
        };
        for player in players {
            ledger.add_player(player, starting_cash)?;
        }
        Ok(ledger)
    }

    /// Opens the account of somebody who has none, with money of the bank.
    pub fn add_player(&mut self, player: PlayerId, cash: Money) -> Result<(), MoneyError> {
        if self.balances.contains_key(&player) {
            return Err(MoneyError::OutOfRange);
        }
        self.balances.insert(player, Money::ZERO);
        let opening = Transfer {
            from: Account::Bank,
            to: Account::Player(player),
            amount: cash,
        };
        self.apply(&[opening]).inspect_err(|_| {
            self.balances.remove(&player);
        })
    }

    /// Balance of a player. Someone outside the match owns nothing.
    #[must_use]
    pub fn balance(&self, player: PlayerId) -> Money {
        self.balances.get(&player).copied().unwrap_or_default()
    }

    /// Applies every transfer in order, or none of them.
    pub fn apply(&mut self, transfers: &[Transfer]) -> Result<(), MoneyError> {
        let mut next = self.clone();
        for transfer in transfers {
            next.debit(transfer.from, transfer.amount)?;
            next.credit(transfer.to, transfer.amount)?;
        }
        *self = next;
        Ok(())
    }

    #[must_use]
    pub fn is_balanced(&self) -> bool {
        let players: i64 = self.balances.values().map(|balance| balance.cents()).sum();
        players + self.bank_cents == 0
    }

    fn debit(&mut self, account: Account, amount: Money) -> Result<(), MoneyError> {
        match account {
            Account::Bank => self.bank_cents = add_cents(self.bank_cents, -amount.cents())?,
            Account::Player(player) => {
                let balance = self
                    .balances
                    .get_mut(&player)
                    .ok_or(MoneyError::Insufficient)?;
                *balance = balance.checked_sub(amount)?;
            }
        }
        Ok(())
    }

    fn credit(&mut self, account: Account, amount: Money) -> Result<(), MoneyError> {
        match account {
            Account::Bank => self.bank_cents = add_cents(self.bank_cents, amount.cents())?,
            Account::Player(player) => {
                let balance = self
                    .balances
                    .get_mut(&player)
                    .ok_or(MoneyError::OutOfRange)?;
                *balance = balance.checked_add(amount)?;
            }
        }
        Ok(())
    }
}

fn add_cents(a: i64, b: i64) -> Result<i64, MoneyError> {
    a.checked_add(b).ok_or(MoneyError::OutOfRange)
}

#[cfg(test)]
mod tests {
    use super::*;

    const ANA: PlayerId = PlayerId(0);
    const BIA: PlayerId = PlayerId(1);

    fn money(cents: i64) -> Money {
        Money::from_cents(cents).unwrap()
    }

    fn pay(from: Account, to: Account, cents: i64) -> Transfer {
        Transfer {
            from,
            to,
            amount: money(cents),
        }
    }

    #[test]
    fn a_failed_batch_changes_nothing() {
        let mut ledger = Ledger::open([ANA, BIA], money(100)).unwrap();
        let before = ledger.clone();
        let result = ledger.apply(&[
            pay(Account::Player(ANA), Account::Player(BIA), 60),
            pay(Account::Player(ANA), Account::Bank, 60),
        ]);
        assert_eq!(result, Err(MoneyError::Insufficient));
        assert_eq!(ledger, before);
    }

    #[test]
    fn money_is_conserved() {
        let mut ledger = Ledger::open([ANA, BIA], money(100)).unwrap();
        ledger
            .apply(&[
                pay(Account::Player(ANA), Account::Player(BIA), 100),
                pay(Account::Bank, Account::Player(ANA), 7),
            ])
            .unwrap();
        assert_eq!(ledger.balance(ANA), money(7));
        assert_eq!(ledger.balance(BIA), money(200));
        assert!(ledger.is_balanced());
    }

    #[test]
    fn unknown_players_cannot_move_money() {
        let mut ledger = Ledger::open([ANA], money(100)).unwrap();
        let ghost = Account::Player(PlayerId(9));
        assert!(
            ledger
                .apply(&[pay(ghost, Account::Player(ANA), 1)])
                .is_err()
        );
        assert!(
            ledger
                .apply(&[pay(Account::Player(ANA), ghost, 1)])
                .is_err()
        );
        assert_eq!(ledger.balance(ANA), money(100));
    }
}
