//! Loans from the bank and between players.
//!
//! Proposals are public and signed loans are private. As with offers, a refusal may only
//! mention the money of whoever sent the command.

use sa_domain::{BasisPoints, LoanId, Money, MoneyError, PlayerId, PropertyId, ProposalId};
use sa_economy::{Account, Loan, with_interest};

use super::talks::{Promised, Subject};
use super::victory::total;
use super::{Game, MAX_OPEN_PROPOSALS, Outcome};
use crate::{
    CreditOffer, CreditTier, CreditView, GameEvent, LoanProposal, LoanView, NameRules, RuleError,
};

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
        self.check_bank_lends(actor)?;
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
            builds_name: amount >= self.content.rules.credit.name.counts_from,
        });
        let round = self.round;
        self.player_mut(actor)?.last_loan = Some(round);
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
            builds_name: false,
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
        let refusal = self.check_bank_lends(player).err();
        let (limit, rate_bps) = match refusal {
            Some(_) => (Money::ZERO, self.credit_rate(player)),
            None => (self.credit_limit(player), self.credit_rate(player)),
        };
        let tier = self.credit_tier(player);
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
            name: self.name_of(player),
            tier: tier.map(|it| it.code.clone()).unwrap_or_default(),
            next_name: rules
                .tiers
                .iter()
                .map(|it| it.from)
                .find(|&from| from > self.name_of(player)),
            power: self.property_power(player),
            ceiling: self.credit_ceiling(player),
            owed: self.owed_by(player),
            open_loans: self.bank_loans_of(player),
            most_loans: tier.map_or(0, |it| it.open_loans),
            next_round: self
                .next_loan_round(player)
                .filter(|&round| round > self.round),
            refusal: refusal.map(|it| it.code().into()),
            offers: offers.collect(),
        }
    }

    /// What the properties of this person would raise at the bank. Collateral already answers for
    /// another loan.
    fn property_power(&self, player: PlayerId) -> Money {
        let free = self.owned_by(player).into_iter();
        let free = free.filter(|&property| !self.is_mortgaged(property));
        total(free.map(|property| self.bank_price(property).unwrap_or_default()))
    }

    fn credit_tier(&self, player: PlayerId) -> Option<&CreditTier> {
        self.content.rules.credit.tier(self.name_of(player))
    }

    fn name_of(&self, player: PlayerId) -> u8 {
        self.player(player).map_or(0, |it| it.name)
    }

    /// The most that this person may owe in all, to the bank and to friends, for the bank to lend.
    fn credit_ceiling(&self, player: PlayerId) -> Money {
        let Some(tier) = self.credit_tier(player) else {
            return Money::ZERO;
        };
        let by_power = self.property_power(player).scale(tier.power);
        let ceiling = by_power.and_then(|it| it.checked_add(tier.personal));
        ceiling.unwrap_or(Money::MAX)
    }

    fn credit_limit(&self, player: PlayerId) -> Money {
        let left = self
            .credit_ceiling(player)
            .checked_sub(self.owed_by(player));
        left.unwrap_or(Money::ZERO)
    }

    fn bank_loans_of(&self, player: PlayerId) -> u8 {
        let mine = self.loans.iter();
        let mine = mine.filter(|loan| loan.borrower == player && loan.lender.is_none());
        u8::try_from(mine.count()).unwrap_or(u8::MAX)
    }

    fn next_loan_round(&self, player: PlayerId) -> Option<u32> {
        let last = self.player(player).ok()?.last_loan?;
        Some(last.saturating_add(self.credit_tier(player)?.wait_rounds))
    }

    /// Whether the bank listens at all, before any amount.
    fn check_bank_lends(&self, player: PlayerId) -> Result<(), RuleError> {
        let most = self.credit_tier(player).map_or(0, |it| it.open_loans);
        if self.bank_loans_of(player) >= most {
            return Err(RuleError::TooManyLoans);
        }
        if self
            .next_loan_round(player)
            .is_some_and(|round| round > self.round)
        {
            return Err(RuleError::CreditTooSoon);
        }
        Ok(())
    }

    fn credit_rate(&self, player: PlayerId) -> BasisPoints {
        let rules = &self.content.rules.credit;
        let surcharge = self.credit_tier(player).map_or(0, |it| it.surcharge.0);
        let rate = self.interest().0.saturating_add(surcharge);
        BasisPoints(rate.clamp(0, rules.max_interest.0))
    }

    pub(super) fn improve_name(&mut self, player: PlayerId, points: u8) -> Outcome {
        let player = self.player_mut(player)?;
        player.name = player.name.saturating_add(points).min(NameRules::BEST);
        Ok(())
    }

    pub(super) fn stain_name(&mut self, player: PlayerId, points: u8) -> Outcome {
        let player = self.player_mut(player)?;
        player.name = player.name.saturating_sub(points);
        Ok(())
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
