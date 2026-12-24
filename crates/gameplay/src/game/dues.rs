//! What players owe: collection, relief by the creditor, foreclosure and bankruptcy.
//!
//! Obligations wait in a queue and are settled one at a time, only while their debtor is in
//! turn. `next_phase` remembers what the turn was about to do.

use sa_domain::{LoanId, Money, PlayerId, PropertyId};
use sa_economy::{Account, Loan};
use serde::{Deserialize, Serialize};

use super::{Game, Outcome, Phase};
use crate::{GameEvent, RuleError};

/// One obligation. No creditor means the bank.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct Debt {
    pub creditor: Option<PlayerId>,
    pub amount: Money,
    /// The property visited, when this is its rent.
    pub property: Option<PropertyId>,
    /// The loan behind this obligation, when it is an installment.
    pub loan: Option<LoanId>,
    /// How many installments the debtor asked for, while the creditor thinks.
    pub proposed_installments: Option<u8>,
}

impl Debt {
    pub(super) fn to(creditor: Option<PlayerId>, amount: Money) -> Self {
        Self {
            creditor,
            amount,
            ..Self::default()
        }
    }
}

/// An obligation that was not collected yet.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) struct Claim {
    pub debtor: PlayerId,
    pub debt: Debt,
}

impl Game {
    /// Adds an obligation of the player in turn. [`Game::proceed`] collects it.
    pub(super) fn charge(&mut self, debtor: PlayerId, debt: Debt) {
        if !debt.amount.is_zero() {
            self.claims.push_back(Claim { debtor, debt });
        }
    }

    /// Asks anyone for money. Whoever is not in turn and cannot pay settles it when the turn
    /// comes.
    pub(super) fn demand(
        &mut self,
        debtor: PlayerId,
        debt: Debt,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        if debtor == self.turn || debt.amount.is_zero() {
            self.charge(debtor, debt);
        } else if self.balance(debtor) >= debt.amount {
            self.collect(debtor, debt)?;
            events.push(paid(debtor, debt));
        } else {
            self.charge(debtor, debt);
            events.push(pending(debtor, debt));
        }
        Ok(())
    }

    /// Collects everything the player in turn owes and then moves on to `next`. Stops at the
    /// first obligation that the cash does not cover.
    pub(super) fn proceed(&mut self, next: Phase, events: &mut Vec<GameEvent>) -> Outcome {
        self.next_phase = next;
        let debtor = self.turn;
        while let Some(debt) = self.take_claim(debtor) {
            if self.balance(debtor) < debt.amount {
                self.phase = Phase::AwaitingPayment { debt };
                events.push(pending(debtor, debt));
                if debt.loan.is_some() {
                    self.player_mut(debtor)?.late_installments += 1;
                    events.push(GameEvent::InstallmentLate { player: debtor });
                }
                return Ok(());
            }
            self.collect(debtor, debt)?;
            events.push(match debt.loan {
                Some(_) => GameEvent::InstallmentPaid {
                    player: debtor,
                    creditor: debt.creditor,
                },
                None => paid(debtor, debt),
            });
        }
        self.phase = if self.hand_is_over_limit(debtor) {
            Phase::AwaitingDiscard
        } else {
            next
        };
        Ok(())
    }

    /// One installment of each loan falls due at the start of the turn.
    pub(super) fn charge_installments(&mut self, debtor: PlayerId) {
        let due: Vec<Debt> = self
            .loans
            .iter()
            .filter(|loan| loan.borrower == debtor)
            .map(|loan| Debt {
                creditor: loan.lender,
                amount: loan.next_installment(),
                loan: Some(loan.id),
                ..Debt::default()
            })
            .collect();
        for debt in due {
            self.charge(debtor, debt);
        }
    }

    pub(super) fn pay_debt(&mut self, actor: PlayerId, events: &mut Vec<GameEvent>) -> Outcome {
        let debt = self.check_debt(actor)?;
        self.collect(actor, debt)?;
        // The table already knew this amount, even if it is an installment.
        events.push(paid(actor, debt));
        self.proceed(self.next_phase, events)
    }

    pub(super) fn forgive_debt(
        &mut self,
        actor: PlayerId,
        amount: Money,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let (creditor, mut debt) = self.check_creditor(actor)?;
        if amount.is_zero() || amount > debt.amount {
            return Err(RuleError::InvalidAmount.into());
        }
        debt.amount = debt.amount.checked_sub(amount)?;
        debt.proposed_installments = None;
        self.reduce_loan(debt.loan, amount);
        self.phase = Phase::AwaitingPayment { debt };
        events.push(GameEvent::DebtForgiven {
            creditor,
            debtor: self.turn,
            amount,
        });
        if debt.amount.is_zero() {
            return self.proceed(self.next_phase, events);
        }
        Ok(())
    }

    pub(super) fn propose_installments(&mut self, actor: PlayerId, count: u8) -> Outcome {
        let mut debt = self.check_debt(actor)?;
        if debt.creditor.is_none() {
            return Err(RuleError::BankNeverNegotiates.into());
        }
        self.check_installments(count)?;
        debt.proposed_installments = Some(count);
        self.phase = Phase::AwaitingPayment { debt };
        Ok(())
    }

    pub(super) fn answer_installments(
        &mut self,
        actor: PlayerId,
        accept: bool,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let (creditor, mut debt) = self.check_creditor(actor)?;
        let count = debt
            .proposed_installments
            .take()
            .ok_or(RuleError::WrongPhase)?;
        if !accept {
            self.phase = Phase::AwaitingPayment { debt };
            return Ok(());
        }
        let debtor = self.turn;
        self.reduce_loan(debt.loan, debt.amount);
        let id = LoanId(self.new_id());
        self.loans.push(Loan {
            id,
            lender: Some(creditor),
            borrower: debtor,
            installment: debt.amount.split(count),
            balance: debt.amount,
            collateral: None,
        });
        events.push(GameEvent::InstallmentsAgreed { creditor, debtor });
        self.proceed(self.next_phase, events)
    }

    pub(super) fn foreclose(&mut self, actor: PlayerId, events: &mut Vec<GameEvent>) -> Outcome {
        let (_, debt) = self.check_creditor(actor)?;
        let (loan, collateral) = self.collateral_of(debt).ok_or(RuleError::NoCollateral)?;
        self.seize(loan, collateral, events)
    }

    /// Final failure: the remaining cash goes to the creditor and the titles to the bank.
    ///
    /// Collateral is executed first, so giving up on a secured installment only costs the
    /// collateral. That also frees the table when the creditor does not answer.
    pub(super) fn declare_bankruptcy(
        &mut self,
        actor: PlayerId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let debt = self.check_debt(actor)?;
        let remaining = self.balance(actor);
        if remaining >= debt.amount {
            return Err(RuleError::CanStillPay.into());
        }
        if let Some((loan, collateral)) = self.collateral_of(debt) {
            return self.seize(loan, collateral, events);
        }
        self.pay(Account::Player(actor), account_of(debt.creditor), remaining)?;
        self.player_mut(actor)?.bankrupt = true;
        events.push(GameEvent::PlayerBankrupt { player: actor });
        self.clear_estate(actor);
        self.drop_broken_offers(events);
        self.pass_turn(events)
    }

    /// Everything that belonged to someone who left goes back to the bank or stops existing.
    pub(super) fn clear_estate(&mut self, player: PlayerId) {
        for property in self.property_ids() {
            if self.check_owner(player, property).is_ok() {
                self.set_owner(property, None);
            }
        }
        if self.attack.is_some_and(|attack| attack.by == player) {
            self.attack = None;
        }
        if let Some(owner) = self.players.iter_mut().find(|it| it.id == player) {
            owner.jailed = None;
            owner.free_rents = 0;
            for card in std::mem::take(&mut owner.hand) {
                self.deck.discard(card);
            }
        }
        self.loans.retain(|loan| loan.borrower != player);
        for loan in &mut self.loans {
            if loan.lender == Some(player) {
                loan.lender = None;
            }
        }
        self.claims.retain(|claim| claim.debtor != player);
        for claim in &mut self.claims {
            if claim.debt.creditor == Some(player) {
                claim.debt.creditor = None;
            }
        }
    }

    fn collect(&mut self, debtor: PlayerId, debt: Debt) -> Outcome {
        self.pay(
            Account::Player(debtor),
            account_of(debt.creditor),
            debt.amount,
        )?;
        self.reduce_loan(debt.loan, debt.amount);
        Ok(())
    }

    /// Next obligation of this player. Loans are read again, because the credit may have been
    /// sold or settled since the start of the turn.
    fn take_claim(&mut self, debtor: PlayerId) -> Option<Debt> {
        loop {
            let index = self.claims.iter().position(|it| it.debtor == debtor)?;
            let mut debt = self.claims.remove(index)?.debt;
            let Some(id) = debt.loan else {
                return Some(debt);
            };
            if let Some(loan) = self.loans.iter().find(|loan| loan.id == id) {
                debt.creditor = loan.lender;
                debt.amount = loan.next_installment();
                return Some(debt);
            }
        }
    }

    fn reduce_loan(&mut self, id: Option<LoanId>, amount: Money) {
        for loan in self.loans.iter_mut().filter(|loan| Some(loan.id) == id) {
            loan.reduce(amount);
        }
        self.loans.retain(|loan| !loan.balance.is_zero());
    }

    fn collateral_of(&self, debt: Debt) -> Option<(LoanId, PropertyId)> {
        let loan = self.loans.iter().find(|loan| Some(loan.id) == debt.loan)?;
        Some((loan.id, loan.collateral?))
    }

    /// The collateral pays for the whole loan, whatever each one is worth.
    fn seize(
        &mut self,
        loan: LoanId,
        property: PropertyId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let debtor = self.turn;
        let creditor = self.check_debt(debtor)?.creditor;
        self.loans.retain(|item| item.id != loan);
        self.set_owner(property, creditor);
        events.push(GameEvent::Foreclosed {
            creditor,
            debtor,
            property,
        });
        self.drop_broken_offers(events);
        self.proceed(self.next_phase, events)
    }

    fn check_debt(&self, actor: PlayerId) -> Result<Debt, RuleError> {
        self.check_turn(actor)?;
        match self.phase {
            Phase::AwaitingPayment { debt } => Ok(debt),
            _ => Err(RuleError::WrongPhase),
        }
    }

    fn check_creditor(&self, actor: PlayerId) -> Result<(PlayerId, Debt), RuleError> {
        match self.phase {
            Phase::AwaitingPayment { debt } if debt.creditor == Some(actor) => Ok((actor, debt)),
            Phase::AwaitingPayment { .. } => Err(RuleError::NotYourCredit),
            _ => Err(RuleError::WrongPhase),
        }
    }
}

fn account_of(creditor: Option<PlayerId>) -> Account {
    creditor.map_or(Account::Bank, Account::Player)
}

const fn pending(player: PlayerId, debt: Debt) -> GameEvent {
    GameEvent::ObligationPending {
        player,
        creditor: debt.creditor,
        amount: debt.amount,
    }
}

const fn paid(player: PlayerId, debt: Debt) -> GameEvent {
    GameEvent::ObligationPaid {
        player,
        creditor: debt.creditor,
        amount: debt.amount,
    }
}
