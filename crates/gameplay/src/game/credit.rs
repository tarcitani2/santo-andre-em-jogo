//! Loans from the bank and between players.
//!
//! Proposals are public and signed loans are private. As with offers, a refusal may only
//! mention the money of whoever sent the command.

use sa_domain::{BasisPoints, LoanId, Money, MoneyError, PlayerId, PropertyId, ProposalId};
use sa_economy::{Account, Loan, credit_limit, with_interest};

use super::talks::{Promised, Subject};
use super::victory::total;
use super::{Game, MAX_OPEN_PROPOSALS, Outcome};
use crate::{CreditOffer, CreditView, GameEvent, LoanProposal, LoanView, RuleError};

/// Amounts offered by the bank, as shares of the limit, rounded down to R$ 1 thousand.
const OFFERED_SHARES: [BasisPoints; 4] = [
    BasisPoints(2_500),
    BasisPoints(5_000),
    BasisPoints(7_500),
    BasisPoints(10_000),
];
const ROUND_AMOUNT: i64 = 100_000;

impl Game {
    pub(super) fn borrow(
        &mut self,
        actor: PlayerId,
        amount: Money,
        installments: u8,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        self.check_turn(actor)?;
        self.check_installments(installments)?;
        if amount.is_zero() {
            return Err(RuleError::InvalidAmount.into());
        }
        if amount > self.credit_limit(actor) {
            return Err(RuleError::CreditDenied.into());
        }
        let balance = with_interest(amount, self.credit_rate(actor), installments)?;
        self.pay(Account::Bank, Account::Player(actor), amount)?;
        let id = LoanId(self.new_id());
        self.loans.push(Loan {
            id,
            lender: None,
            borrower: actor,
            installment: balance.split(installments),
            balance,
            collateral: None,
        });
        events.push(GameEvent::BankLoanTaken { player: actor });
        Ok(())
    }

    pub(super) fn propose_loan(
        &mut self,
        terms: LoanProposal,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let (actor, lender, borrower) = (terms.by, terms.lender, terms.borrower);
        if lender == borrower || (actor != lender && actor != borrower) {
            return Err(RuleError::NotYourCredit.into());
        }
        let mine = self.loan_proposals.iter().filter(|item| item.by == actor);
        if mine.count() >= MAX_OPEN_PROPOSALS {
            return Err(RuleError::TooManyOffers.into());
        }
        let other = if actor == lender { borrower } else { lender };
        self.check_not_refused(actor, other, &Subject::Loan)?;
        self.count_proposal(actor)?;
        if terms.principal.is_zero() || terms.installment.is_zero() {
            return Err(RuleError::InvalidAmount.into());
        }
        if !(1..=self.content.rules.credit.max_installments).contains(&terms.installments) {
            return Err(RuleError::InvalidInstallments.into());
        }
        // Checked here so that signing it later cannot fail.
        terms.installment.times(u32::from(terms.installments))?;
        self.check_loan(&terms)?;
        if actor == lender && self.balance(actor) < terms.principal {
            return Err(MoneyError::Insufficient.into());
        }
        events.push(GameEvent::LoanProposed {
            proposal: terms.id,
            by: actor,
            lender,
            borrower,
        });
        self.promise(actor, Promised::Loan(terms.id));
        self.loan_proposals.push(terms);
        Ok(())
    }

    pub(super) fn answer_loan(
        &mut self,
        actor: PlayerId,
        proposal: ProposalId,
        accept: bool,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let terms = self.loan_proposal(proposal)?;
        let other = if terms.by == terms.lender {
            terms.borrower
        } else {
            terms.lender
        };
        if actor != other {
            return Err(RuleError::NotYourCredit.into());
        }
        if accept {
            self.check_loan(&terms)?;
            let has_money = self.balance(terms.lender) >= terms.principal;
            if actor == terms.lender && !has_money {
                return Err(MoneyError::Insufficient.into());
            }
        }
        self.loan_proposals.retain(|item| item.id != proposal);
        if !accept {
            self.note_refusal(terms.by, actor, Subject::Loan);
            events.push(GameEvent::LoanRefused { proposal });
            return Ok(());
        }
        let (lender, borrower) = (terms.lender, terms.borrower);
        let funds = self.pay(
            Account::Player(lender),
            Account::Player(borrower),
            terms.principal,
        );
        if funds.is_err() {
            events.push(GameEvent::LoanExpired { proposal });
            return Ok(());
        }
        let id = LoanId(self.new_id());
        self.loans.push(Loan {
            id,
            lender: Some(lender),
            borrower,
            installment: terms.installment,
            balance: terms.installment.times(u32::from(terms.installments))?,
            collateral: terms.collateral,
        });
        events.push(GameEvent::LoanSigned { lender, borrower });
        Ok(())
    }

    /// The interest was fixed when the loan was signed, so paying before gives no discount: it
    /// frees the next turns and, at the end, the collateral.
    pub(super) fn pay_ahead(
        &mut self,
        actor: PlayerId,
        id: LoanId,
        installments: u8,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        self.check_management(actor)?;
        let loan = *self
            .loans
            .iter()
            .find(|loan| loan.id == id && loan.borrower == actor)
            .ok_or(RuleError::NotYourDebt)?;
        if installments == 0 || u32::from(installments) > loan.remaining() {
            return Err(RuleError::InvalidInstallments.into());
        }
        // Somebody may be about to buy this credit as it is.
        if self.is_in_dispute(|terms| {
            terms.gives.loans.contains(&id) || terms.receives.loans.contains(&id)
        }) {
            return Err(RuleError::WindowOpen.into());
        }
        let amount = loan.cost_of(installments)?;
        let creditor = loan.lender.map_or(Account::Bank, Account::Player);
        self.pay(Account::Player(actor), creditor, amount)?;
        self.reduce_loan(Some(id), amount);
        events.push(GameEvent::LoanPaidAhead {
            player: actor,
            creditor: loan.lender,
            settled: amount == loan.balance,
        });
        Ok(())
    }

    pub(super) fn withdraw_loan(
        &mut self,
        actor: PlayerId,
        proposal: ProposalId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        if self.loan_proposal(proposal)?.by != actor {
            return Err(RuleError::NotYourCredit.into());
        }
        self.check_may_withdraw(actor, Promised::Loan(proposal))?;
        self.loan_proposals.retain(|item| item.id != proposal);
        events.push(GameEvent::LoanRefused { proposal });
        Ok(())
    }

    /// Withdraws proposals that lost a side or the collateral.
    pub(super) fn drop_broken_loans(&mut self, events: &mut Vec<GameEvent>) {
        let (valid, broken) = std::mem::take(&mut self.loan_proposals)
            .into_iter()
            .partition(|terms| {
                matches!(
                    self.check_loan(terms),
                    Ok(()) | Err(RuleError::WindowOpen | RuleError::MustHonor)
                )
            });
        self.loan_proposals = valid;
        events.extend(
            broken
                .into_iter()
                .map(|LoanProposal { id: proposal, .. }| GameEvent::LoanExpired { proposal }),
        );
    }

    /// Private: what the bank still lends to this player, and at which price.
    #[must_use]
    pub fn credit(&self, player: PlayerId) -> CreditView {
        let rules = &self.content.rules.credit;
        let (limit, rate_bps) = (self.credit_limit(player), self.credit_rate(player));
        let mut amounts: Vec<Money> = OFFERED_SHARES
            .into_iter()
            .filter_map(|share| Some(limit.scale(share).ok()?.round_down(ROUND_AMOUNT)))
            .filter(|amount| !amount.is_zero())
            .collect();
        amounts.dedup();
        let offers = amounts.into_iter().flat_map(|amount| {
            let counts = rules.min_installments..=rules.max_installments;
            counts.filter_map(move |installments| {
                let total = with_interest(amount, rate_bps, installments).ok()?;
                Some(CreditOffer {
                    amount,
                    installments,
                    installment: total.split(installments),
                })
            })
        });
        CreditView {
            limit,
            rate_bps,
            max_installments: rules.max_installments,
            offers: offers.collect(),
        }
    }

    fn credit_limit(&self, player: PlayerId) -> Money {
        let share = self.content.rules.credit.limit;
        credit_limit(self.net_worth(player), self.owed_by(player), share)
    }

    fn credit_rate(&self, player: PlayerId) -> BasisPoints {
        let rules = &self.content.rules.credit;
        let late = self.player(player).map_or(0, |it| it.late_installments);
        let late = i32::try_from(late).unwrap_or(i32::MAX);
        let surcharge = rules.late_surcharge.0.saturating_mul(late);
        BasisPoints(self.interest().0.saturating_add(surcharge)).min(rules.max_interest)
    }

    /// Private: the loans in which this player is one of the sides.
    pub(crate) fn loans_of(&self, player: PlayerId) -> Vec<LoanView> {
        self.loans
            .iter()
            .filter(|loan| loan.borrower == player || loan.lender == Some(player))
            .map(LoanView::from)
            .collect()
    }

    pub(super) fn owed_by(&self, player: PlayerId) -> Money {
        let mine = self.loans.iter().filter(|loan| loan.borrower == player);
        total(mine.map(|loan| loan.balance))
    }

    pub(super) fn owed_to(&self, player: PlayerId) -> Money {
        let mine = self.loans.iter().filter(|it| it.lender == Some(player));
        total(mine.map(|loan| loan.balance))
    }

    pub(super) fn is_mortgaged(&self, property: PropertyId) -> bool {
        self.loans
            .iter()
            .any(|loan| loan.collateral == Some(property))
    }

    pub(super) fn check_installments(&self, count: u8) -> Result<(), RuleError> {
        let rules = &self.content.rules.credit;
        if (rules.min_installments..=rules.max_installments).contains(&count) {
            Ok(())
        } else {
            Err(RuleError::InvalidInstallments)
        }
    }

    /// Checks only what everybody can see: who plays and whether the collateral is free.
    fn check_loan(&self, terms: &LoanProposal) -> Result<(), RuleError> {
        for side in [terms.lender, terms.borrower] {
            if !self.is_active(side) {
                return Err(RuleError::OutOfMatch);
            }
        }
        let Some(collateral) = terms.collateral else {
            return Ok(());
        };
        if self.title(collateral)?.owner != Some(terms.borrower) {
            return Err(RuleError::TitleUnavailable);
        }
        if self.is_mortgaged(collateral) {
            return Err(RuleError::Mortgaged);
        }
        // Otherwise someone could escape from a sale by mortgaging the street.
        self.check_not_tied(|terms| terms.mentions(collateral))
    }

    fn loan_proposal(&self, id: ProposalId) -> Result<LoanProposal, RuleError> {
        self.loan_proposals
            .iter()
            .find(|item| item.id == id)
            .cloned()
            .ok_or(RuleError::UnknownProposal)
    }
}
