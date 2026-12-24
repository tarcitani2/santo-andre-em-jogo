//! Offers in the context of a match: who owns what, who can pay, and execution.
//!
//! Privacy rule: a refusal may mention only the balance of the player who sent the
//! command. Otherwise anyone could probe a rival's cash by publishing offers.

use sa_contracts::{Bundle, ContractError, Negotiation, Offer, Stage, Terms, WindowOutcome};
use sa_domain::{LogicalTime, MoneyError, NegotiationId, OfferId, PlayerId, PropertyId};
use sa_economy::{Account, Transfer};

use super::{Game, MAX_OPEN_PROPOSALS, Outcome, is_in_window};
use crate::{CloseReason, GameEvent, RuleError};

impl Game {
    /// Resolves windows that expired by `now` and then the time limit of the match.
    /// Safe to call at any time, any number of times.
    pub fn advance(&mut self, now: LogicalTime) -> Vec<GameEvent> {
        let mut events = Vec::new();
        if self.is_finished() {
            return events;
        }
        // A window that would close after the end of the match never closes.
        let limit = self.goals.deadline();
        let due = limit.map_or(now, |limit| now.min(limit));
        self.close_windows(due, &mut events);
        self.close_attack(due, &mut events);
        self.settle_goals(&mut events);
        self.settle_time(now, &mut events);
        events
    }

    fn close_windows(&mut self, now: LogicalTime, events: &mut Vec<GameEvent>) {
        for index in 0..self.negotiations.len() {
            // At most one window exists, so stopping after the first expiry is enough.
            let negotiation = &mut self.negotiations[index];
            let (id, owner) = (negotiation.id(), negotiation.owner());
            match negotiation.close_window(now) {
                WindowOutcome::StillOpen => {}
                WindowOutcome::AwaitingOwner => {
                    events.push(GameEvent::DecisionPending {
                        negotiation: id,
                        owner,
                    });
                    break;
                }
                WindowOutcome::Execute(offer) => {
                    self.settle(id, owner, &offer, events);
                    break;
                }
            }
        }
    }

    /// When [`Game::advance`] will next have something to do.
    #[must_use]
    pub fn next_deadline(&self) -> Option<LogicalTime> {
        self.negotiations
            .iter()
            .filter_map(|item| match item.stage() {
                Stage::Window { closes_at } => Some(closes_at),
                Stage::Open { .. } | Stage::Deciding => None,
            })
            .chain(self.attack.map(|attack| attack.closes_at))
            .chain(self.goals.deadline())
            .min()
    }

    /// Whether everybody is watching a countdown: a sale or a sabotage.
    #[must_use]
    pub fn window_is_open(&self) -> bool {
        self.is_under_attack() || self.negotiations.iter().any(is_in_window)
    }

    #[must_use]
    pub const fn is_under_attack(&self) -> bool {
        self.attack.is_some()
    }

    pub(super) fn publish_offer(
        &mut self,
        actor: PlayerId,
        owner: PlayerId,
        terms: Terms,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let mine = self
            .negotiations
            .iter()
            .filter(|item| item.buyer() == actor);
        if mine.count() >= MAX_OPEN_PROPOSALS {
            return Err(RuleError::TooManyOffers.into());
        }
        let id = NegotiationId(self.new_id());
        self.check_traders(owner, actor)?;
        self.check_titles(owner, actor, &terms)?;
        self.check_own_cash(actor, &terms.gives)?;
        self.negotiations
            .push(Negotiation::publish(id, owner, actor, terms)?);
        events.push(GameEvent::OfferPublished {
            negotiation: id,
            buyer: actor,
            owner,
        });
        Ok(())
    }

    pub(super) fn counter_offer(
        &mut self,
        actor: PlayerId,
        id: NegotiationId,
        version: u32,
        terms: Terms,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let current = self.negotiation(id)?;
        let (owner, buyer) = (current.owner(), current.buyer());
        self.check_traders(owner, buyer)?;
        self.check_titles(owner, buyer, &terms)?;
        self.check_own_cash(actor, side_of(actor, owner, &terms))?;
        self.negotiation_mut(id)?.counter(actor, version, terms)?;
        events.push(GameEvent::OfferCountered {
            negotiation: id,
            by: actor,
            version: version + 1,
        });
        Ok(())
    }

    pub(super) fn accept_offer(
        &mut self,
        actor: PlayerId,
        id: NegotiationId,
        version: u32,
        now: LogicalTime,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        if self.window_is_open() {
            return Err(RuleError::WindowOpen.into());
        }
        let current = self.negotiation(id)?;
        let (owner, buyer) = (current.owner(), current.buyer());
        self.check_traders(owner, buyer)?;
        let terms = &current.opening().ok_or(ContractError::WrongStage)?.terms;
        self.check_titles(owner, buyer, terms)?;
        self.check_own_cash(actor, side_of(actor, owner, terms))?;
        let closes_at = now.plus(self.content.rules.intervention_window_ms);
        self.negotiation_mut(id)?
            .accept(actor, version, closes_at)?;
        events.push(GameEvent::WindowOpened {
            negotiation: id,
            by: actor,
        });
        Ok(())
    }

    pub(super) fn close_offer(
        &mut self,
        actor: PlayerId,
        id: NegotiationId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let current = self.negotiation(id)?;
        current.check_close(actor)?;
        let reason = if actor == current.owner() {
            CloseReason::Refused
        } else {
            CloseReason::Withdrawn
        };
        self.remove_negotiation(id, reason, events);
        Ok(())
    }

    pub(super) fn intervene(
        &mut self,
        actor: PlayerId,
        id: NegotiationId,
        terms: Terms,
        now: LogicalTime,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let owner = self.negotiation(id)?.owner();
        self.check_traders(owner, actor)?;
        self.check_titles(owner, actor, &terms)?;
        self.check_own_cash(actor, &terms.gives)?;
        let offer = self.negotiation_mut(id)?.intervene(actor, terms, now)?;
        events.push(GameEvent::RivalOffer {
            negotiation: id,
            offer,
            buyer: actor,
        });
        Ok(())
    }

    pub(super) fn choose_offer(
        &mut self,
        actor: PlayerId,
        id: NegotiationId,
        offer: OfferId,
        version: u32,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let chosen = self.negotiation(id)?.choose(actor, offer, version)?.clone();
        self.check_traders(actor, chosen.buyer)?;
        self.check_own_cash(actor, &chosen.terms.receives)?;
        self.settle(id, actor, &chosen, events);
        Ok(())
    }

    pub(super) fn keep_property(
        &mut self,
        actor: PlayerId,
        id: NegotiationId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        self.negotiation(id)?.check_final_decision(actor)?;
        self.remove_negotiation(id, CloseReason::OwnerKept, events);
        Ok(())
    }

    /// Withdraws proposals that can no longer happen after titles changed hands.
    pub(super) fn drop_broken_offers(&mut self, events: &mut Vec<GameEvent>) {
        let broken: Vec<(NegotiationId, OfferId)> = self
            .negotiations
            .iter()
            .flat_map(|item| item.offers().map(move |offer| (item, offer)))
            .filter(|(item, offer)| {
                self.check_titles(item.owner(), offer.buyer, &offer.terms)
                    .is_err()
            })
            .map(|(item, offer)| (item.id(), offer.id))
            .collect();
        for (id, offer) in broken {
            self.expire_offer(id, offer, events);
        }
        self.drop_broken_loans(events);
        self.drop_broken_requests(events);
    }

    /// Withdraws every offer that includes a property after it lost value.
    pub(super) fn void_offers_about(&mut self, property: PropertyId, events: &mut Vec<GameEvent>) {
        let about: Vec<(NegotiationId, OfferId)> = self
            .negotiations
            .iter()
            .flat_map(|item| item.offers().map(move |offer| (item, offer)))
            .filter(|(_, offer)| includes(offer, property))
            .map(|(item, offer)| (item.id(), offer.id))
            .collect();
        for (id, offer) in about {
            self.expire_offer(id, offer, events);
        }
    }

    /// Whether the property is part of the sale that everybody is watching.
    pub(super) fn is_in_dispute(&self, property: PropertyId) -> bool {
        let window = self.negotiations.iter().filter(|item| is_in_window(item));
        window
            .flat_map(Negotiation::offers)
            .any(|offer| includes(offer, property))
    }

    /// Takes one offer out of the dispute, which ends when none is left.
    fn expire_offer(&mut self, id: NegotiationId, offer: OfferId, events: &mut Vec<GameEvent>) {
        let Ok(negotiation) = self.negotiation_mut(id) else {
            return;
        };
        let expired = negotiation.withdraw_broken(|item| item.id == offer);
        if negotiation.offers().next().is_none() {
            self.remove_negotiation(id, CloseReason::ConditionsChanged, events);
            return;
        }
        events.extend(expired.into_iter().map(|item| GameEvent::OfferExpired {
            negotiation: id,
            offer: item.id,
            buyer: item.buyer,
        }));
    }

    /// Executes the whole deal, or drops the offer without moving anything.
    fn settle(
        &mut self,
        id: NegotiationId,
        owner: PlayerId,
        offer: &Offer,
        events: &mut Vec<GameEvent>,
    ) {
        if self.exchange(owner, offer).is_err() {
            self.expire_offer(id, offer.id, events);
            return;
        }
        self.negotiations.retain(|item| item.id() != id);
        events.push(GameEvent::DealClosed {
            negotiation: id,
            owner,
            buyer: offer.buyer,
            terms: offer.terms.clone(),
        });
        self.drop_broken_offers(events);
    }

    fn exchange(&mut self, owner: PlayerId, offer: &Offer) -> Outcome {
        let Terms { gives, receives } = &offer.terms;
        self.check_titles(owner, offer.buyer, &offer.terms)?;
        let (seller, buyer) = (Account::Player(owner), Account::Player(offer.buyer));
        // The ledger is the last step that can fail. Titles move only after it succeeds.
        self.ledger.apply(&[
            Transfer {
                from: buyer,
                to: seller,
                amount: gives.cash,
            },
            Transfer {
                from: seller,
                to: buyer,
                amount: receives.cash,
            },
        ])?;
        for &property in &gives.properties {
            self.set_owner(property, Some(owner));
        }
        for &property in &receives.properties {
            self.set_owner(property, Some(offer.buyer));
        }
        Ok(())
    }

    fn remove_negotiation(
        &mut self,
        id: NegotiationId,
        reason: CloseReason,
        events: &mut Vec<GameEvent>,
    ) {
        self.negotiations.retain(|item| item.id() != id);
        events.push(GameEvent::NegotiationClosed {
            negotiation: id,
            reason,
        });
    }

    /// Titles are public, so any player may learn that one of them is not available.
    fn check_titles(
        &self,
        owner: PlayerId,
        buyer: PlayerId,
        terms: &Terms,
    ) -> Result<(), RuleError> {
        let sides = [(owner, &terms.receives), (buyer, &terms.gives)];
        for (holder, bundle) in sides {
            if !self.is_active(holder) {
                return Err(RuleError::OutOfMatch);
            }
            for &property in &bundle.properties {
                if self.title(property)?.owner != Some(holder) {
                    return Err(RuleError::TitleUnavailable);
                }
                if self.is_mortgaged(property) {
                    return Err(RuleError::Mortgaged);
                }
            }
        }
        Ok(())
    }

    /// Whoever is in prison does not trade. Everybody can see who is there.
    fn check_traders(&self, owner: PlayerId, buyer: PlayerId) -> Result<(), RuleError> {
        self.check_free(owner)?;
        self.check_free(buyer)
    }

    fn check_own_cash(&self, actor: PlayerId, bundle: &Bundle) -> Result<(), MoneyError> {
        if self.balance(actor) < bundle.cash {
            return Err(MoneyError::Insufficient);
        }
        Ok(())
    }

    fn negotiation(&self, id: NegotiationId) -> Result<&Negotiation, RuleError> {
        self.negotiations
            .iter()
            .find(|item| item.id() == id)
            .ok_or(RuleError::UnknownNegotiation)
    }

    fn negotiation_mut(&mut self, id: NegotiationId) -> Result<&mut Negotiation, RuleError> {
        self.negotiations
            .iter_mut()
            .find(|item| item.id() == id)
            .ok_or(RuleError::UnknownNegotiation)
    }
}

fn includes(offer: &Offer, property: PropertyId) -> bool {
    let sides = [&offer.terms.gives, &offer.terms.receives];
    sides.iter().any(|side| side.properties.contains(&property))
}

fn side_of(actor: PlayerId, owner: PlayerId, terms: &Terms) -> &Bundle {
    if actor == owner {
        &terms.receives
    } else {
        &terms.gives
    }
}
