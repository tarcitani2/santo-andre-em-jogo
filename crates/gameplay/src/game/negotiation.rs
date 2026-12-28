//! Offers in the context of a match: who owns what, who can pay, and execution.
//!
//! Privacy rule: a refusal may mention only the balance of the player who sent the
//! command. Otherwise anyone could probe a rival's cash by publishing offers.

use sa_contracts::{Bundle, ContractError, Negotiation, Offer, Stage, Terms, WindowOutcome};
use sa_domain::{LogicalTime, MoneyError, NegotiationId, OfferId, PlayerId, PropertyId};

use super::talks::{Promised, Subject};
use super::{Debt, Game, MAX_OPEN_PROPOSALS, Outcome, is_in_window};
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
        self.settle_forced_debt(due, &mut events);
        self.drop_broken_offers(&mut events);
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
            .chain(self.debt_deadline)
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
        let about = Subject::Trade(terms.receives.properties.clone());
        self.check_not_refused(actor, owner, &about)?;
        self.count_proposal(actor)?;
        let id = NegotiationId(self.new_id());
        self.check_traders(owner, actor)?;
        self.check_disclosure(actor, &terms.receives, &Bundle::default())?;
        self.check_assets(owner, actor, &terms)?;
        self.check_own_cash(actor, &terms.gives)?;
        self.promise(actor, Promised::Deal(id));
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
        if version > self.content.rules.talks.counters {
            return Err(RuleError::TooManyCounters.into());
        }
        let current = self.negotiation(id)?;
        let (owner, buyer) = (current.owner(), current.buyer());
        let shown = current.opening().map(|offer| offer.terms.clone());
        let shown = shown.unwrap_or_default();
        let is_owner = actor == owner;
        self.check_disclosure(
            actor,
            if is_owner {
                &terms.gives
            } else {
                &terms.receives
            },
            if is_owner {
                &shown.gives
            } else {
                &shown.receives
            },
        )?;
        self.check_traders(owner, buyer)?;
        self.check_assets(owner, buyer, &terms)?;
        self.check_own_cash(actor, side_of(actor, owner, &terms))?;
        self.negotiation_mut(id)?.counter(actor, version, terms)?;
        self.promise(actor, Promised::Deal(id));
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
        self.check_assets(owner, buyer, terms)?;
        self.check_own_cash(actor, side_of(actor, owner, terms))?;
        self.count_dispute()?;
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
        self.check_may_withdraw(actor, Promised::Deal(id))?;
        let (owner, buyer) = (current.owner(), current.buyer());
        let about = Subject::Trade(current.subject().properties.clone());
        let reason = if actor == owner {
            self.note_refusal(buyer, owner, about);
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
        let current = self.negotiation(id)?;
        let (owner, shown) = (current.owner(), current.subject().clone());
        self.check_disclosure(actor, &terms.receives, &shown)?;
        self.check_traders(owner, actor)?;
        self.check_assets(owner, actor, &terms)?;
        self.check_own_cash(actor, &terms.gives)?;
        // A cover in the last seconds gives everybody time to see it and to answer.
        let rules = &self.content.rules;
        let answer_by = now.plus(rules.answer_window_ms);
        let longest = rules.max_extension_ms;
        let negotiation = self.negotiation_mut(id)?;
        let offer = negotiation.intervene(actor, terms, now)?;
        negotiation.extend_window(answer_by, longest);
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

    /// Withdraws every proposal that can no longer happen. Runs after each change of the match,
    /// so that nothing on the table depends on something that is gone.
    pub(super) fn drop_broken_offers(&mut self, events: &mut Vec<GameEvent>) {
        let broken: Vec<(NegotiationId, OfferId)> = self
            .negotiations
            .iter()
            .flat_map(|item| item.offers().map(move |offer| (item, offer)))
            .filter(|(item, offer)| {
                self.check_assets(item.owner(), offer.buyer, &offer.terms)
                    .is_err()
            })
            .map(|(item, offer)| (item.id(), offer.id))
            .collect();
        for (id, offer) in broken {
            self.expire_offer(id, offer, events);
        }
        self.drop_listings(events, |game, listing| game.check_listing(listing).is_err());
        self.drop_broken_loans(events);
        self.drop_broken_requests(events);
    }

    /// Withdraws every offer that includes a property after it lost value.
    pub(super) fn void_offers_about(&mut self, property: PropertyId, events: &mut Vec<GameEvent>) {
        let about: Vec<(NegotiationId, OfferId)> = self
            .negotiations
            .iter()
            .flat_map(|item| item.offers().map(move |offer| (item, offer)))
            .filter(|(_, offer)| offer.terms.mentions(property))
            .map(|(item, offer)| (item.id(), offer.id))
            .collect();
        for (id, offer) in about {
            self.expire_offer(id, offer, events);
        }
        self.drop_listings(events, |_, listing| listing.terms.mentions(property));
    }

    /// Whether the sale that everybody is watching involves something. Its owner agreed to it
    /// and cannot make it worse, or impossible, before the time is up.
    pub(super) fn is_in_dispute(&self, involves: impl Fn(&Terms) -> bool) -> bool {
        let window = self.negotiations.iter().filter(|item| is_in_window(item));
        window
            .flat_map(Negotiation::offers)
            .any(|offer| involves(&offer.terms))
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
        let Ok(missing) = self.exchange(owner, offer) else {
            self.expire_offer(id, offer.id, events);
            return;
        };
        self.negotiations.retain(|item| item.id() != id);
        events.push(GameEvent::DealClosed {
            negotiation: id,
            owner,
            buyer: offer.buyer,
            terms: Box::new(offer.terms.clone()),
        });
        // Whoever wanted these properties did not know about the new partners and guests.
        for property in granted(&offer.terms) {
            self.void_offers_about(property, events);
        }
        // Both fail only if the money of the table overflows, and then nothing else would work.
        if let Some((debtor, debt)) = missing {
            let _ = self.owe(debtor, debt, events);
        }
        let _ = self.review_turn(events);
    }

    /// Whoever offered more than what was left in the pocket keeps the deal and the debt.
    fn owe(&mut self, debtor: PlayerId, debt: Debt, events: &mut Vec<GameEvent>) -> Outcome {
        if let Some(creditor) = debt.creditor {
            events.push(GameEvent::DealOwed {
                player: debtor,
                creditor,
                amount: debt.amount,
            });
        }
        self.demand(debtor, debt, events)?;
        self.proceed_if_quiet(events)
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

    /// Whoever is in prison does not trade. Everybody can see who is there.
    pub(super) fn check_traders(&self, owner: PlayerId, buyer: PlayerId) -> Result<(), RuleError> {
        self.check_free(owner)?;
        self.check_free(buyer)
    }

    pub(super) fn check_own_cash(
        &self,
        actor: PlayerId,
        bundle: &Bundle,
    ) -> Result<(), MoneyError> {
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

fn granted(terms: &Terms) -> Vec<PropertyId> {
    terms
        .gives
        .granted()
        .chain(terms.receives.granted())
        .collect()
}

fn side_of(actor: PlayerId, owner: PlayerId, terms: &Terms) -> &Bundle {
    if actor == owner {
        &terms.receives
    } else {
        &terms.gives
    }
}
