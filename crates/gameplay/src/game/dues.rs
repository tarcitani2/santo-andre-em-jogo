//! What players owe: collection, relief by the creditor, foreclosure and bankruptcy.
//!
//! Obligations wait in a queue and are settled one at a time, only while their debtor is in
//! turn. `next_phase` remembers what the turn was about to do.

use std::collections::BTreeMap;

use sa_domain::{BasisPoints, LoanId, LogicalTime, Money, MoneyError, PlayerId, PropertyId};
use sa_economy::{Account, Loan, Transfer};
use serde::{Deserialize, Serialize};

use super::{Game, Outcome, Phase};
use crate::{BillView, GameEvent, RuleError};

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
            events.push(paid(debtor, debt));
            self.collect(debtor, debt, events)?;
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
                    self.stain_name(debtor, self.content.rules.credit.name.late)?;
                    events.push(GameEvent::InstallmentLate { player: debtor });
                }
                return Ok(());
            }
            if self
                .loans
                .iter()
                .any(|loan| Some(loan.id) == debt.loan && loan.builds_name)
            {
                self.improve_name(debtor, self.content.rules.credit.name.on_time)?;
            }
            let shown = match debt.loan {
                Some(_) => GameEvent::InstallmentPaid {
                    player: debtor,
                    creditor: debt.creditor,
                },
                None => paid(debtor, debt),
            };
            events.push(shown);
            self.collect(debtor, debt, events)?;
        }
        self.phase = if self.hand_is_over_limit(debtor) {
            Phase::AwaitingDiscard
        } else {
            next
        };
        Ok(())
    }

    /// Collects what was just charged, unless the turn already waits for something else.
    pub(super) fn proceed_if_quiet(&mut self, events: &mut Vec<GameEvent>) -> Outcome {
        match self.phase {
            Phase::AwaitingRoll | Phase::AwaitingEndTurn => self.proceed(self.phase, events),
            _ => Ok(()),
        }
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
        // The table already knew this amount, even if it is an installment.
        events.push(paid(actor, debt));
        self.collect(actor, debt, events)?;
        self.debt_deadline = None;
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
            self.debt_deadline = None;
            return self.proceed(self.next_phase, events);
        }
        Ok(())
    }

    pub(super) fn propose_installments(&mut self, actor: PlayerId, count: u8) -> Outcome {
        let mut debt = self.check_debt(actor)?;
        if self.debt_deadline.is_some() {
            return Err(RuleError::WrongPhase.into());
        }
        if debt.creditor.is_none() {
            return Err(RuleError::BankNeverNegotiates.into());
        }
        self.check_installments(count)?;
        self.count_proposal(actor)?;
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
        // Partners also wait for their part, each with a credit of their own.
        for (lender, part) in self.split_rent(creditor, debt) {
            if lender == debtor || part.is_zero() {
                continue;
            }
            let id = LoanId(self.new_id());
            self.loans.push(Loan {
                id,
                lender: Some(lender),
                borrower: debtor,
                installment: part.split(count),
                balance: part,
                collateral: None,
                builds_name: false,
            });
        }
        events.push(GameEvent::InstallmentsAgreed { creditor, debtor });
        self.debt_deadline = None;
        self.proceed(self.next_phase, events)
    }

    pub(super) fn foreclose(&mut self, actor: PlayerId, events: &mut Vec<GameEvent>) -> Outcome {
        let (_, debt) = self.check_creditor(actor)?;
        let (loan, collateral) = self.collateral_of(debt).ok_or(RuleError::NoCollateral)?;
        self.seize(loan, collateral, events)
    }

    /// Final failure: the bank keeps the titles, sells them and pays every creditor in proportion.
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
        self.debt_deadline = None;
        let owed = self.debts_of(actor, debt);
        let raised = remaining.checked_add(self.sale_of_estate(actor)?)?;
        self.player_mut(actor)?.is_out = true;
        events.push(GameEvent::PlayerBankrupt { player: actor });
        self.pay(Account::Player(actor), Account::Bank, remaining)?;
        self.clear_estate(actor);
        self.share_estate(actor, raised, &owed, events)?;
        self.pass_turn(events)
    }

    /// Everything this player owes to each one: the pending obligation, those that wait for the
    /// turn and what is left of the loans. The bank comes as nobody.
    fn debts_of(&self, debtor: PlayerId, pending: Debt) -> BTreeMap<Option<PlayerId>, Money> {
        let waiting = self.claims.iter().filter(|claim| claim.debtor == debtor);
        let bills = std::iter::once(pending)
            .chain(waiting.map(|claim| claim.debt))
            // An installment is already part of its loan.
            .filter(|debt| debt.loan.is_none())
            .flat_map(|debt| match debt.creditor {
                Some(creditor) => self
                    .split_rent(creditor, debt)
                    .into_iter()
                    .map(|(id, amount)| (Some(id), amount))
                    .collect(),
                None => vec![(None, debt.amount)],
            });
        let loans = self.loans.iter().filter(|loan| loan.borrower == debtor);
        let mut owed: BTreeMap<Option<PlayerId>, Money> = BTreeMap::new();
        for (creditor, amount) in bills.chain(loans.map(|loan| (loan.lender, loan.balance))) {
            // Nobody owes the own part of a rent.
            if creditor != Some(debtor) && !amount.is_zero() {
                let total = owed.entry(creditor).or_default();
                *total = total.checked_add(amount).unwrap_or(Money::MAX);
            }
        }
        owed
    }

    /// Private: what this player has to pay besides the loans, the most urgent first.
    pub(crate) fn bills_of(&self, player: PlayerId) -> Vec<BillView> {
        let pending = match self.phase {
            Phase::AwaitingPayment { debt } if self.turn == player => Some(debt),
            _ => None,
        };
        let waiting = self.claims.iter().filter(|claim| claim.debtor == player);
        pending
            .into_iter()
            .chain(waiting.map(|claim| claim.debt))
            // An installment is already part of its loan.
            .filter(|debt| debt.loan.is_none())
            .map(|debt| BillView {
                creditor: debt.creditor,
                amount: debt.amount,
                property: debt.property,
            })
            .collect()
    }

    /// What the bank gives for all the properties of this player.
    fn sale_of_estate(&self, player: PlayerId) -> Result<Money, MoneyError> {
        self.owned_by(player)
            .into_iter()
            .try_fold(Money::ZERO, |total, property| {
                total.checked_add(self.bank_price(property)?)
            })
    }

    /// The bank pays each creditor the same share of the debt, and nobody more than it. What is
    /// left over, and the cents that do not divide, stay with the bank.
    fn share_estate(
        &mut self,
        debtor: PlayerId,
        raised: Money,
        owed: &BTreeMap<Option<PlayerId>, Money>,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let total: i128 = owed.values().map(|it| i128::from(it.cents())).sum();
        let raised = i128::from(raised.cents()).min(total);
        for (&creditor, debt) in owed {
            let part = i128::from(debt.cents()) * raised / total.max(1);
            let amount = Money::from_cents(i64::try_from(part).unwrap_or(0))?;
            if let Some(creditor) = creditor.filter(|&id| self.is_active(id)) {
                self.pay(Account::Bank, Account::Player(creditor), amount)?;
            }
            events.push(GameEvent::EstatePaid {
                player: debtor,
                creditor,
                amount,
            });
        }
        Ok(())
    }

    /// Everything that belonged to someone who left goes back to the bank or stops existing.
    pub(super) fn clear_estate(&mut self, player: PlayerId) {
        for property in self.property_ids() {
            if self.check_owner(player, property).is_ok() {
                self.set_owner(property, None);
            }
        }
        if self.attack.is_some_and(|attack| {
            attack.by == player
                || (attack.property.is_none() && attack.target_player == Some(player))
        }) {
            self.attack = None;
        }
        if let Some(owner) = self.players.iter_mut().find(|it| it.id == player) {
            owner.jailed = None;
            owner.free_rents = 0;
            for card in std::mem::take(&mut owner.hand) {
                self.deck.discard(card);
            }
        }
        for title in &mut self.titles {
            title.shares.remove(&player);
            title.passes.remove(&player);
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
        if let Phase::AwaitingPayment { debt } = &mut self.phase
            && debt.creditor == Some(player)
        {
            debt.creditor = None;
            debt.proposed_installments = None;
        }
        if self.turn == player {
            self.debt_deadline = None;
        }
    }

    /// The debtor pays the creditor, who passes on what belongs to the partners.
    pub(super) fn collect(
        &mut self,
        debtor: PlayerId,
        debt: Debt,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let mut transfers = vec![Transfer {
            from: Account::Player(debtor),
            to: account_of(debt.creditor),
            amount: debt.amount,
        }];
        if let (Some(owner), Some(property)) = (debt.creditor, debt.property) {
            let parts = self.split_rent(owner, debt);
            for (partner, amount) in parts.into_iter().filter(|&(id, _)| id != owner) {
                transfers.push(Transfer {
                    from: Account::Player(owner),
                    to: Account::Player(partner),
                    amount,
                });
                events.push(GameEvent::SharePaid {
                    owner,
                    partner,
                    property,
                    amount,
                });
            }
        }
        self.ledger.apply(&transfers)?;
        self.reduce_loan(debt.loan, debt.amount);
        Ok(())
    }

    /// How much of a rent stays with the creditor and how much goes to each partner.
    pub(super) fn split_rent(&self, creditor: PlayerId, debt: Debt) -> Vec<(PlayerId, Money)> {
        let title = debt.property.and_then(|id| self.title(id).ok());
        let shares = title.into_iter().flat_map(|title| &title.shares);
        let mut left = debt.amount;
        let mut parts = Vec::new();
        for (&partner, &bps) in shares.filter(|&(&partner, _)| partner != creditor) {
            let rate = BasisPoints(i32::from(bps));
            let part = debt.amount.scale(rate).unwrap_or_default().min(left);
            left = left.checked_sub(part).unwrap_or_default();
            parts.push((partner, part));
        }
        parts.push((creditor, left));
        parts
    }

    /// The pending obligation may have changed hands, or be over, after a deal.
    pub(super) fn review_turn(&mut self, events: &mut Vec<GameEvent>) -> Outcome {
        match self.phase {
            Phase::AwaitingPayment { mut debt } if debt.loan.is_some() => {
                let loan = self.loans.iter().find(|loan| Some(loan.id) == debt.loan);
                let Some(lender) = loan.map(|loan| loan.lender) else {
                    self.debt_deadline = None;
                    return self.proceed(self.next_phase, events);
                };
                if debt.creditor != lender {
                    debt.creditor = lender;
                    debt.proposed_installments = None;
                    self.phase = Phase::AwaitingPayment { debt };
                }
                Ok(())
            }
            Phase::AwaitingFare { property }
                if self
                    .owner_of(property)
                    .is_none_or(|owner| owner == self.turn) =>
            {
                self.proceed(Phase::AwaitingEndTurn, events)
            }
            Phase::AwaitingDiscard if !self.hand_is_over_limit(self.turn) => {
                self.proceed(self.next_phase, events)
            }
            _ => Ok(()),
        }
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

    pub(super) fn reduce_loan(&mut self, id: Option<LoanId>, amount: Money) {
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
        self.stain_name(debtor, self.content.rules.credit.name.foreclosed)?;
        events.push(GameEvent::Foreclosed {
            creditor,
            debtor,
            property,
        });
        self.debt_deadline = None;
        self.proceed(self.next_phase, events)
    }

    /// Resolves a forced debt whose deadline expired: pays if cash now covers it, otherwise
    /// declares bankruptcy automatically.
    pub(super) fn settle_forced_debt(&mut self, now: LogicalTime, events: &mut Vec<GameEvent>) {
        if !self.debt_deadline.is_some_and(|deadline| now >= deadline) {
            return;
        }
        self.debt_deadline = None;
        while let Phase::AwaitingPayment { debt } = self.phase {
            if self.is_finished() {
                break;
            }
            let debtor = self.turn;
            let result = if self.balance(debtor) >= debt.amount {
                self.pay_debt(debtor, events)
            } else {
                self.declare_bankruptcy(debtor, events)
            };
            if result.is_err() || self.turn != debtor {
                break;
            }
        }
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
