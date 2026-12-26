//! What can change hands in a deal, and the exchange itself.
//!
//! Titles are public, but cards and credits are not. Nobody may ask for one that its holder
//! did not show, or a refusal would tell what somebody has.

use sa_contracts::{Bundle, Offer, Terms};
use sa_domain::{PlayerId, PropertyId};
use sa_economy::{Account, Transfer};

use super::{Debt, Game};
use crate::{GameError, LoanView, RuleError, ShownItems};

impl Game {
    /// Moves everything or nothing. Money is the exception: nobody gets out of a deal by spending
    /// it before, so what is missing comes back as a debt to the other side.
    pub(super) fn exchange(
        &mut self,
        owner: PlayerId,
        offer: &Offer,
    ) -> Result<Option<(PlayerId, Debt)>, GameError> {
        let (buyer, Terms { gives, receives }) = (offer.buyer, &offer.terms);
        self.check_assets(owner, buyer, &offer.terms)?;
        // Money goes only one way: the terms were validated.
        let (payer, creditor, price) = if gives.cash.is_zero() {
            (owner, buyer, receives.cash)
        } else {
            (buyer, owner, gives.cash)
        };
        let amount = price.min(self.balance(payer));
        let missing = price.checked_sub(amount)?;
        // The ledger is the last step that can fail. The rest moves only after it succeeds.
        self.ledger.apply(&[Transfer {
            from: Account::Player(payer),
            to: Account::Player(creditor),
            amount,
        }])?;
        let sides = [(buyer, owner, gives), (owner, buyer, receives)];
        for (from, to, bundle) in sides {
            for &property in &bundle.properties {
                self.set_owner(property, Some(to));
            }
            for &card in &bundle.cards {
                self.player_mut(from)?.hand.retain(|&id| id != card);
                self.player_mut(to)?.hand.push(card);
            }
            for loan in &mut self.loans {
                if bundle.loans.contains(&loan.id) {
                    loan.lender = Some(to);
                }
            }
        }
        // Whoever buys the own debt owes nothing.
        self.loans.retain(|loan| loan.lender != Some(loan.borrower));
        // Grants come last, over the owners that the deal leaves.
        for (_, to, bundle) in sides {
            for pass in &bundle.passes {
                let visits = self.title_mut(pass.property)?.passes.entry(to).or_default();
                *visits = visits.saturating_add(pass.visits);
            }
            for share in &bundle.shares {
                let bps = self
                    .title_mut(share.property)?
                    .shares
                    .entry(to)
                    .or_default();
                *bps = bps.saturating_add(share.bps);
            }
        }
        Ok((!missing.is_zero()).then(|| (payer, Debt::to(Some(creditor), missing))))
    }

    /// Checks that both sides still have everything the terms promise.
    pub(super) fn check_assets(
        &self,
        owner: PlayerId,
        buyer: PlayerId,
        terms: &Terms,
    ) -> Result<(), RuleError> {
        self.check_side(owner, &terms.receives, &terms.gives)?;
        self.check_side(buyer, &terms.gives, &terms.receives)
    }

    pub(super) fn check_side(
        &self,
        holder: PlayerId,
        outgoing: &Bundle,
        incoming: &Bundle,
    ) -> Result<(), RuleError> {
        if !self.is_active(holder) {
            return Err(RuleError::OutOfMatch);
        }
        for &property in &outgoing.properties {
            if self.title(property)?.owner != Some(holder) {
                return Err(RuleError::TitleUnavailable);
            }
            self.check_unmortgaged(property)?;
        }
        for property in outgoing.granted() {
            // Someone who is buying a street can already give part of its rent.
            let arrives = incoming.properties.contains(&property);
            let stays = self.title(property)?.owner == Some(holder)
                && !outgoing.properties.contains(&property);
            if !arrives && !stays {
                return Err(RuleError::TitleUnavailable);
            }
            self.check_unmortgaged(property)?;
        }
        for share in &outgoing.shares {
            let partners = self.title(share.property)?.shares.iter();
            let promised: u32 = partners
                .filter(|&(&partner, _)| partner != holder)
                .map(|(_, &bps)| u32::from(bps))
                .sum();
            let limit = u32::try_from(self.content.rules.max_shares.0).unwrap_or(0);
            if promised + u32::from(share.bps) > limit {
                return Err(RuleError::TooManyShares);
            }
        }
        let hand = &self.player(holder)?.hand;
        let is_credit = |id| {
            let mut loans = self.loans.iter();
            loans.any(|loan| loan.id == id && loan.lender == Some(holder))
        };
        let has_cards = outgoing.cards.iter().all(|card| hand.contains(card));
        if !has_cards || !outgoing.loans.iter().all(|&id| is_credit(id)) {
            return Err(RuleError::ItemUnavailable);
        }
        let limit = usize::from(self.content.rules.hand_limit);
        let gains = incoming.cards.len() > outgoing.cards.len();
        if gains && hand.len() + incoming.cards.len() > limit + outgoing.cards.len() {
            return Err(RuleError::HandFull);
        }
        Ok(())
    }

    /// `wanted` comes from the other side, which already put `shown` on the table.
    pub(super) fn check_disclosure(
        &self,
        actor: PlayerId,
        wanted: &Bundle,
        shown: &Bundle,
    ) -> Result<(), RuleError> {
        // A borrower knows the own debt and may try to buy it.
        let is_mine = |id| {
            let mut loans = self.loans.iter();
            loans.any(|loan| loan.id == id && loan.borrower == actor)
        };
        let knows_cards = wanted.cards.is_subset(&shown.cards);
        let mut loans = wanted.loans.difference(&shown.loans);
        if knows_cards && loans.all(|&id| is_mine(id)) {
            Ok(())
        } else {
            Err(RuleError::HiddenItem)
        }
    }

    pub(crate) fn shown_items(&self, terms: &Terms) -> ShownItems {
        let sides = [&terms.gives, &terms.receives];
        let cards = sides.iter().flat_map(|side| &side.cards);
        let is_shown = |id| sides.iter().any(|side| side.loans.contains(id));
        ShownItems {
            cards: cards.filter_map(|&id| self.card_view(id)).collect(),
            loans: self
                .loans
                .iter()
                .filter(|loan| is_shown(&loan.id))
                .map(LoanView::from)
                .collect(),
        }
    }

    pub(super) fn check_unmortgaged(&self, property: PropertyId) -> Result<(), RuleError> {
        if self.is_mortgaged(property) {
            Err(RuleError::Mortgaged)
        } else {
            Ok(())
        }
    }
}
