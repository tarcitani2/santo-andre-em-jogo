//! Notices of sale: the owner speaks first and anybody may accept.

use sa_contracts::{Bundle, Negotiation, Terms};
use sa_domain::{ListingId, LogicalTime, NegotiationId, PlayerId};

use super::{Game, MAX_OPEN_PROPOSALS, Outcome};
use crate::{GameEvent, RuleError, SaleView};

#[derive(Clone, Debug, PartialEq, Eq)]
pub(super) struct Listing {
    id: ListingId,
    owner: PlayerId,
    /// From the point of view of whoever accepts.
    pub terms: Terms,
}

impl Game {
    pub(super) fn publish_sale(
        &mut self,
        actor: PlayerId,
        terms: Terms,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let mine = self.listings.iter().filter(|item| item.owner == actor);
        if mine.count() >= MAX_OPEN_PROPOSALS {
            return Err(RuleError::TooManyOffers.into());
        }
        self.check_free(actor)?;
        terms.validate()?;
        self.check_disclosure(actor, &terms.gives, &Bundle::default())?;
        self.check_own_cash(actor, &terms.receives)?;
        let listing = Listing {
            id: ListingId(self.new_id()),
            owner: actor,
            terms,
        };
        self.check_listing(&listing)?;
        events.push(GameEvent::SalePublished {
            listing: listing.id,
            owner: actor,
        });
        self.listings.push(listing);
        Ok(())
    }

    /// Opens the same dispute as an accepted offer, so the others can still outbid.
    pub(super) fn accept_sale(
        &mut self,
        actor: PlayerId,
        id: ListingId,
        now: LogicalTime,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        if self.window_is_open() {
            return Err(RuleError::WindowOpen.into());
        }
        let Listing { owner, terms, .. } = self.listing(id)?.clone();
        self.check_traders(owner, actor)?;
        let negotiation = NegotiationId(self.new_id());
        let closes_at = now.plus(self.content.rules.intervention_window_ms);
        let sale = Negotiation::from_sale(negotiation, owner, actor, terms.clone(), closes_at)?;
        self.check_assets(owner, actor, &terms)?;
        self.check_own_cash(actor, &terms.gives)?;
        self.listings.retain(|item| item.id != id);
        self.negotiations.push(sale);
        events.push(GameEvent::WindowOpened {
            negotiation,
            by: actor,
        });
        Ok(())
    }

    pub(super) fn withdraw_sale(
        &mut self,
        actor: PlayerId,
        id: ListingId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        if self.listing(id)?.owner != actor {
            return Err(RuleError::UnknownSale.into());
        }
        self.listings.retain(|item| item.id != id);
        events.push(GameEvent::SaleWithdrawn { listing: id });
        Ok(())
    }

    /// Withdraws the notices that `is_over` points out.
    pub(super) fn drop_listings(
        &mut self,
        events: &mut Vec<GameEvent>,
        is_over: impl Fn(&Self, &Listing) -> bool,
    ) {
        let over: Vec<ListingId> = self
            .listings
            .iter()
            .filter(|listing| is_over(self, listing))
            .map(|listing| listing.id)
            .collect();
        self.listings.retain(|listing| !over.contains(&listing.id));
        let withdrawn = |listing| GameEvent::SaleWithdrawn { listing };
        events.extend(over.into_iter().map(withdrawn));
    }

    /// Whether the owner still has everything the notice promises.
    pub(super) fn check_listing(&self, listing: &Listing) -> Result<(), RuleError> {
        self.check_side(listing.owner, &listing.terms.receives, &listing.terms.gives)
    }

    pub(crate) fn sale_views(&self) -> Vec<SaleView> {
        self.listings
            .iter()
            .map(|listing| SaleView {
                id: listing.id,
                owner: listing.owner,
                terms: listing.terms.clone(),
                shown: self.shown_items(&listing.terms),
            })
            .collect()
    }

    fn listing(&self, id: ListingId) -> Result<&Listing, RuleError> {
        self.listings
            .iter()
            .find(|item| item.id == id)
            .ok_or(RuleError::UnknownSale)
    }
}
