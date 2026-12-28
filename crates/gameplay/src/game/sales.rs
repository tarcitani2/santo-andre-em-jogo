//! Notices of sale, where the owner speaks first and anybody may accept, and the sale to the bank.

use sa_contracts::{Bundle, Negotiation, Terms};
use sa_domain::{ListingId, LogicalTime, Money, MoneyError, NegotiationId, PlayerId, PropertyId};
use sa_economy::Account;

use super::{Debt, Game, MAX_OPEN_PROPOSALS, Outcome};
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
        self.count_proposal(actor)?;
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
        self.count_dispute()?;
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

    /// The quick way out of a tight spot, in one's own turn: the bank always buys, and always
    /// for less. The partners take their part of the price, because their rent ends here.
    pub(super) fn sell_to_bank(
        &mut self,
        actor: PlayerId,
        property: PropertyId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        self.check_turn(actor)?;
        self.check_free(actor)?;
        self.check_owner(actor, property)?;
        self.check_unmortgaged(property)?;
        self.check_not_tied(|terms| terms.mentions(property))?;
        let price = self.bank_price(property)?;
        events.push(GameEvent::PropertySoldToBank {
            player: actor,
            property,
            price,
        });
        let whole = Debt {
            property: Some(property),
            ..Debt::to(Some(actor), price)
        };
        for (holder, amount) in self.split_rent(actor, whole) {
            self.pay(Account::Bank, Account::Player(holder), amount)?;
            if holder != actor {
                events.push(GameEvent::SharePaid {
                    owner: actor,
                    partner: holder,
                    property,
                    amount,
                });
            }
        }
        self.set_owner(property, None);
        self.void_offers_about(property, events);
        Ok(())
    }

    /// Whether the player can sell this property to the bank right now.
    pub(super) fn can_sell_to_bank(&self, player: PlayerId, property: PropertyId) -> bool {
        self.check_free(player).is_ok()
            && self.check_owner(player, property).is_ok()
            && self.check_unmortgaged(property).is_ok()
            && self
                .check_not_tied(|terms| terms.mentions(property))
                .is_ok()
    }

    /// What the player keeps after partners' shares when selling this property to the bank.
    pub(super) fn bank_proceeds(
        &self,
        player: PlayerId,
        property: PropertyId,
    ) -> Result<Money, MoneyError> {
        let price = self.bank_price(property)?;
        let whole = Debt {
            property: Some(property),
            ..Debt::to(Some(player), price)
        };
        Ok(self
            .split_rent(player, whole)
            .into_iter()
            .find_map(|(holder, amount)| (holder == player).then_some(amount))
            .unwrap_or_default())
    }

    /// Cash on hand plus what every currently sellable property would net from the bank.
    pub(super) fn max_bank_liquidation(&self, player: PlayerId) -> Result<Money, MoneyError> {
        self.owned_by(player)
            .into_iter()
            .filter(|&property| self.can_sell_to_bank(player, property))
            .try_fold(self.balance(player), |total, property| {
                total.checked_add(self.bank_proceeds(player, property)?)
            })
    }

    /// Part of the quote, plus what each level of the works gives back.
    pub(super) fn bank_price(&self, property: PropertyId) -> Result<Money, MoneyError> {
        let levels = self
            .title(property)
            .ok()
            .and_then(|title| title.building)
            .map_or(0, |building| u32::from(building.level));
        self.quote(property)
            .scale(self.content.rules.bank_purchase)?
            .checked_add(self.level_refund(property).times(levels)?)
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
