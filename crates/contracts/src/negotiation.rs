use sa_domain::{LogicalTime, NegotiationId, OfferId, PlayerId};

use crate::{Bundle, ContractError, Terms};

/// Terms put on the table by one buyer. Any change produces a new version.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Offer {
    pub id: OfferId,
    pub version: u32,
    pub buyer: PlayerId,
    pub terms: Terms,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Stage {
    /// One side still has to answer the current version.
    Open { awaiting: PlayerId },
    /// Accepted once. Anyone else may still outbid until `closes_at`.
    Window { closes_at: LogicalTime },
    /// The window closed with rivals, so the owner must choose explicitly.
    Deciding,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum WindowOutcome {
    StillOpen,
    /// Nobody intervened: the accepted offer goes ahead.
    Execute(Box<Offer>),
    AwaitingOwner,
}

/// One dispute: a fixed owner, what is wanted from that owner, an opening offer and its rivals.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Negotiation {
    id: NegotiationId,
    owner: PlayerId,
    /// Who published the opening offer.
    buyer: PlayerId,
    /// Everything the owner hands over, except money.
    subject: Bundle,
    /// Offers that can still happen, in order of arrival.
    offers: Vec<Offer>,
    next_offer: OfferId,
    stage: Stage,
    /// When the window would close without any cover.
    first_deadline: Option<LogicalTime>,
}

impl Negotiation {
    pub const OPENING_OFFER: OfferId = OfferId(0);

    pub fn publish(
        id: NegotiationId,
        owner: PlayerId,
        buyer: PlayerId,
        terms: Terms,
    ) -> Result<Self, ContractError> {
        if owner == buyer {
            return Err(ContractError::SelfDealing);
        }
        terms.validate()?;
        Ok(Self {
            id,
            owner,
            buyer,
            subject: terms.receives.assets(),
            offers: vec![Offer {
                id: Self::OPENING_OFFER,
                version: 1,
                buyer,
                terms,
            }],
            next_offer: OfferId(Self::OPENING_OFFER.0 + 1),
            stage: Stage::Open { awaiting: owner },
            first_deadline: None,
        })
    }

    /// The owner had already published these terms, so the first acceptance opens the window.
    pub fn from_sale(
        id: NegotiationId,
        owner: PlayerId,
        buyer: PlayerId,
        terms: Terms,
        closes_at: LogicalTime,
    ) -> Result<Self, ContractError> {
        let mut sale = Self::publish(id, owner, buyer, terms)?;
        sale.stage = Stage::Window { closes_at };
        sale.first_deadline = Some(closes_at);
        Ok(sale)
    }

    #[must_use]
    pub const fn id(&self) -> NegotiationId {
        self.id
    }

    #[must_use]
    pub const fn owner(&self) -> PlayerId {
        self.owner
    }

    #[must_use]
    pub const fn stage(&self) -> Stage {
        self.stage
    }

    /// Who published the opening offer, even if that offer is gone.
    #[must_use]
    pub const fn buyer(&self) -> PlayerId {
        self.buyer
    }

    /// Always present while the stage is `Open`. Later it may have lost its conditions.
    #[must_use]
    pub fn opening(&self) -> Option<&Offer> {
        self.offers
            .iter()
            .find(|offer| offer.id == Self::OPENING_OFFER)
    }

    /// What is in dispute. The properties never change. A counteroffer may change the rest,
    /// and rivals have to ask for exactly the same.
    #[must_use]
    pub const fn subject(&self) -> &Bundle {
        &self.subject
    }

    /// Opening offer first, then rivals in order of arrival.
    pub fn offers(&self) -> impl Iterator<Item = &Offer> {
        self.offers.iter()
    }

    /// Removes the offers whose conditions no longer exist and returns them.
    /// One broken offer never harms the others. Without any offer the dispute is over.
    pub fn withdraw_broken(&mut self, is_broken: impl Fn(&Offer) -> bool) -> Vec<Offer> {
        self.offers
            .extract_if(.., |offer| is_broken(offer))
            .collect()
    }

    /// Replaces the opening terms and hands the decision to the other side.
    pub fn counter(
        &mut self,
        by: PlayerId,
        version: u32,
        terms: Terms,
    ) -> Result<(), ContractError> {
        self.check_answer(by, version)?;
        terms.validate()?;
        if terms.receives.properties != self.subject.properties {
            return Err(ContractError::DifferentSubject);
        }
        self.subject = terms.receives.assets();
        let opening = self.offers.first_mut().ok_or(ContractError::WrongStage)?;
        opening.terms = terms;
        opening.version += 1;
        self.stage = Stage::Open {
            awaiting: self.other_side(by),
        };
        Ok(())
    }

    /// Initial acceptance: nothing changes hands, the dispute window opens.
    pub fn accept(
        &mut self,
        by: PlayerId,
        version: u32,
        closes_at: LogicalTime,
    ) -> Result<(), ContractError> {
        self.check_answer(by, version)?;
        self.stage = Stage::Window { closes_at };
        self.first_deadline = Some(closes_at);
        Ok(())
    }

    /// Keeps the window open at least until `until`, so that nobody wins by covering when there
    /// is no time left to answer. All the extensions together never go beyond `longest_ms`.
    pub fn extend_window(&mut self, until: LogicalTime, longest_ms: u64) {
        if let (Stage::Window { closes_at }, Some(first)) = (self.stage, self.first_deadline) {
            let closes_at = closes_at.max(until.min(first.plus(longest_ms)));
            self.stage = Stage::Window { closes_at };
        }
    }

    /// Checks that `by` may refuse or withdraw the offer before it is accepted.
    pub fn check_close(&self, by: PlayerId) -> Result<(), ContractError> {
        if !matches!(self.stage, Stage::Open { .. }) {
            return Err(ContractError::WrongStage);
        }
        if by != self.owner && by != self.buyer {
            return Err(ContractError::NotYourDecision);
        }
        Ok(())
    }

    /// Adds a rival offer, or a new version of the rival this buyer already has.
    pub fn intervene(
        &mut self,
        buyer: PlayerId,
        terms: Terms,
        now: LogicalTime,
    ) -> Result<OfferId, ContractError> {
        match self.stage {
            Stage::Window { closes_at } if now < closes_at => {}
            Stage::Window { .. } | Stage::Deciding => return Err(ContractError::WindowClosed),
            Stage::Open { .. } => return Err(ContractError::WrongStage),
        }
        if buyer == self.owner {
            return Err(ContractError::SelfDealing);
        }
        terms.validate()?;
        if terms.receives.assets() != self.subject {
            return Err(ContractError::DifferentSubject);
        }
        // A cover that is worse than another, or the same, only wins time.
        if self.offers.iter().any(|offer| offer.terms.honors(&terms)) {
            return Err(ContractError::LowerBid);
        }
        let rival = self
            .offers
            .iter_mut()
            .find(|offer| offer.buyer == buyer && offer.id != Self::OPENING_OFFER);
        if let Some(rival) = rival {
            if !terms.honors(&rival.terms) {
                return Err(ContractError::LowerBid);
            }
            rival.terms = terms;
            rival.version += 1;
            return Ok(rival.id);
        }
        // Buyers have one rival each, so the count is bounded by the room size.
        let id = self.next_offer;
        self.next_offer = OfferId(id.0 + 1);
        self.offers.push(Offer {
            id,
            version: 1,
            buyer,
            terms,
        });
        Ok(id)
    }

    /// Resolves the window once `now` reaches the deadline.
    pub fn close_window(&mut self, now: LogicalTime) -> WindowOutcome {
        match self.stage {
            Stage::Window { closes_at } if now >= closes_at => {}
            _ => return WindowOutcome::StillOpen,
        }
        self.stage = Stage::Deciding;
        match self.offers.as_slice() {
            // The owner agreed to this one and to nothing else.
            [only] if only.id == Self::OPENING_OFFER => {
                WindowOutcome::Execute(Box::new(only.clone()))
            }
            _ => WindowOutcome::AwaitingOwner,
        }
    }

    /// The owner picks one published offer. No new window opens.
    pub fn choose(
        &self,
        by: PlayerId,
        offer: OfferId,
        version: u32,
    ) -> Result<&Offer, ContractError> {
        self.check_final_decision(by)?;
        let chosen = self
            .offers()
            .find(|item| item.id == offer)
            .ok_or(ContractError::UnknownOffer)?;
        if chosen.version != version {
            return Err(ContractError::StaleVersion);
        }
        Ok(chosen)
    }

    /// Checks that `by` is the owner and the window has already closed.
    pub fn check_final_decision(&self, by: PlayerId) -> Result<(), ContractError> {
        if self.stage != Stage::Deciding {
            return Err(ContractError::WrongStage);
        }
        if by != self.owner {
            return Err(ContractError::NotYourDecision);
        }
        Ok(())
    }

    fn check_answer(&self, by: PlayerId, version: u32) -> Result<(), ContractError> {
        let Stage::Open { awaiting } = self.stage else {
            return Err(ContractError::WrongStage);
        };
        if by != awaiting {
            return Err(ContractError::NotYourDecision);
        }
        if self.opening().map(|offer| offer.version) != Some(version) {
            return Err(ContractError::StaleVersion);
        }
        Ok(())
    }

    fn other_side(&self, player: PlayerId) -> PlayerId {
        if player == self.owner {
            self.buyer
        } else {
            self.owner
        }
    }
}

#[cfg(test)]
mod tests {
    use std::collections::BTreeSet;

    use sa_domain::{CardId, Money, PropertyId};

    use super::*;
    use crate::{Pass, Share};

    const JOAO: PlayerId = PlayerId(0);
    const GUSTAVO: PlayerId = PlayerId(1);
    const BIA: PlayerId = PlayerId(2);
    const PEDRO: PlayerId = PlayerId(3);
    const FIGUEIRAS: PropertyId = PropertyId(4);
    const DEADLINE: LogicalTime = LogicalTime(10_000);

    fn cash_for_street(reais: i64) -> Terms {
        Terms {
            gives: Bundle {
                cash: Money::from_cents(reais * 100).unwrap(),
                ..Bundle::default()
            },
            receives: Bundle {
                properties: BTreeSet::from([FIGUEIRAS]),
                ..Bundle::default()
            },
        }
    }

    fn published() -> Negotiation {
        Negotiation::publish(NegotiationId(1), JOAO, GUSTAVO, cash_for_street(300_000)).unwrap()
    }

    fn in_window() -> Negotiation {
        let mut negotiation = published();
        negotiation.accept(JOAO, 1, DEADLINE).unwrap();
        negotiation
    }

    #[test]
    fn plays_the_example_of_the_design_document() {
        let mut deal = in_window();
        deal.intervene(BIA, cash_for_street(350_000), LogicalTime(7_000))
            .unwrap();
        let mut swap = cash_for_street(200_000);
        swap.gives.properties.insert(PropertyId(9));
        let pedro = deal
            .intervene(PEDRO, swap.clone(), LogicalTime(9_000))
            .unwrap();

        assert_eq!(deal.choose(JOAO, pedro, 1), Err(ContractError::WrongStage));
        assert_eq!(deal.close_window(DEADLINE), WindowOutcome::AwaitingOwner);
        assert_eq!(deal.offers().count(), 3);
        assert_eq!(
            deal.choose(BIA, pedro, 1),
            Err(ContractError::NotYourDecision)
        );
        assert_eq!(deal.choose(JOAO, pedro, 1).unwrap().terms, swap);
    }

    #[test]
    fn deadline_accepts_9_9_seconds_and_rejects_10_1() {
        let mut deal = in_window();
        assert!(
            deal.intervene(BIA, cash_for_street(300_001), LogicalTime(9_900))
                .is_ok()
        );
        for late in [10_000, 10_100] {
            assert_eq!(
                deal.intervene(PEDRO, cash_for_street(1), LogicalTime(late)),
                Err(ContractError::WindowClosed)
            );
        }
    }

    #[test]
    fn a_late_cover_leaves_time_to_answer_but_not_forever() {
        let mut deal = in_window();
        deal.extend_window(LogicalTime(9_000), 20_000);
        assert_eq!(
            deal.stage(),
            Stage::Window {
                closes_at: DEADLINE
            },
            "never shorter"
        );
        deal.intervene(BIA, cash_for_street(300_001), LogicalTime(9_900))
            .unwrap();
        deal.extend_window(LogicalTime(24_900), 20_000);
        assert!(
            deal.intervene(GUSTAVO, cash_for_street(300_002), LogicalTime(24_000))
                .is_ok()
        );
        deal.extend_window(LogicalTime(39_000), 20_000);
        assert_eq!(
            deal.stage(),
            Stage::Window {
                closes_at: LogicalTime(30_000)
            }
        );
    }

    #[test]
    fn without_rivals_the_accepted_offer_goes_ahead() {
        let mut deal = in_window();
        assert_eq!(
            deal.close_window(LogicalTime(9_999)),
            WindowOutcome::StillOpen
        );
        let opening = deal.opening().unwrap().clone();
        assert_eq!(
            deal.close_window(DEADLINE),
            WindowOutcome::Execute(Box::new(opening))
        );
        assert_eq!(deal.close_window(DEADLINE), WindowOutcome::StillOpen);
    }

    #[test]
    fn a_counteroffer_needs_consent_and_kills_the_old_version() {
        let mut deal = published();
        deal.counter(JOAO, 1, cash_for_street(400_000)).unwrap();
        assert_eq!(
            deal.accept(JOAO, 2, DEADLINE),
            Err(ContractError::NotYourDecision)
        );
        assert_eq!(
            deal.accept(GUSTAVO, 1, DEADLINE),
            Err(ContractError::StaleVersion)
        );
        assert!(deal.accept(GUSTAVO, 2, DEADLINE).is_ok());
    }

    #[test]
    fn a_rival_can_raise_without_adding_a_second_entry() {
        let mut deal = in_window();
        let first = deal
            .intervene(BIA, cash_for_street(300_001), LogicalTime(1))
            .unwrap();
        let second = deal
            .intervene(BIA, cash_for_street(300_002), LogicalTime(2))
            .unwrap();
        assert_eq!(first, second);
        deal.close_window(DEADLINE);
        assert_eq!(
            deal.choose(JOAO, first, 1),
            Err(ContractError::StaleVersion)
        );
        assert!(deal.choose(JOAO, first, 2).is_ok());
    }

    #[test]
    fn a_cover_has_to_beat_something() {
        let mut deal = in_window();
        for reais in [1, 300_000] {
            assert_eq!(
                deal.intervene(BIA, cash_for_street(reais), LogicalTime(1)),
                Err(ContractError::LowerBid)
            );
        }
        deal.intervene(BIA, cash_for_street(400_000), LogicalTime(1))
            .unwrap();
        assert_eq!(
            deal.intervene(BIA, cash_for_street(350_000), LogicalTime(2)),
            Err(ContractError::LowerBid)
        );
    }

    #[test]
    fn the_original_buyer_can_raise_but_the_accepted_offer_stays() {
        let mut deal = in_window();
        deal.intervene(GUSTAVO, cash_for_street(500_000), LogicalTime(1))
            .unwrap();
        assert_eq!(deal.opening().unwrap().terms, cash_for_street(300_000));
        assert_eq!(deal.offers().count(), 2);
    }

    #[test]
    fn a_broken_offer_leaves_the_others_and_never_reuses_its_id() {
        let mut deal = in_window();
        let bia = deal
            .intervene(BIA, cash_for_street(300_001), LogicalTime(1))
            .unwrap();
        assert_eq!(deal.withdraw_broken(|offer| offer.buyer == BIA).len(), 1);
        let pedro = deal
            .intervene(PEDRO, cash_for_street(300_002), LogicalTime(2))
            .unwrap();
        assert_ne!(bia, pedro);

        // The accepted offer fell. The owner never agreed to the rival, so nothing runs alone.
        deal.withdraw_broken(|offer| offer.id == Negotiation::OPENING_OFFER);
        assert_eq!(deal.close_window(DEADLINE), WindowOutcome::AwaitingOwner);
        assert_eq!(
            deal.choose(JOAO, Negotiation::OPENING_OFFER, 1),
            Err(ContractError::UnknownOffer)
        );
        assert!(deal.choose(JOAO, pedro, 1).is_ok());
    }

    #[test]
    fn rejects_malformed_terms() {
        let publish = |owner, terms| Negotiation::publish(NegotiationId(1), owner, BIA, terms);
        assert_eq!(
            publish(BIA, cash_for_street(1)),
            Err(ContractError::SelfDealing)
        );

        let mut nothing = cash_for_street(1);
        nothing.receives.properties.clear();
        assert_eq!(publish(JOAO, nothing), Err(ContractError::NothingRequested));

        let mut both = cash_for_street(1);
        both.receives.cash = Money::from_cents(1).unwrap();
        assert_eq!(publish(JOAO, both), Err(ContractError::CashBothWays));

        let mut circular = cash_for_street(1);
        circular.gives.properties.insert(FIGUEIRAS);
        assert_eq!(
            publish(JOAO, circular),
            Err(ContractError::SamePropertyBothWays)
        );

        let mut other = cash_for_street(1);
        other.receives.properties = BTreeSet::from([PropertyId(0)]);
        assert_eq!(
            in_window().intervene(BIA, other, LogicalTime(1)),
            Err(ContractError::DifferentSubject)
        );
    }

    #[test]
    fn a_sale_starts_with_the_window_already_open() {
        let terms = cash_for_street(300_000);
        let mut sale =
            Negotiation::from_sale(NegotiationId(1), JOAO, GUSTAVO, terms, DEADLINE).unwrap();
        assert!(
            sale.intervene(BIA, cash_for_street(300_001), LogicalTime(1))
                .is_ok()
        );
        assert_eq!(sale.close_window(DEADLINE), WindowOutcome::AwaitingOwner);
        let own =
            Negotiation::from_sale(NegotiationId(1), JOAO, JOAO, cash_for_street(1), DEADLINE);
        assert_eq!(own, Err(ContractError::SelfDealing));
    }

    #[test]
    fn rivals_dispute_everything_that_the_owner_added() {
        let pass = Pass {
            property: PropertyId(1),
            visits: 2,
        };
        let mut generous = cash_for_street(300_000);
        generous.receives.passes.insert(pass);
        let mut deal = published();
        deal.counter(JOAO, 1, generous.clone()).unwrap();
        deal.accept(GUSTAVO, 2, DEADLINE).unwrap();
        assert_eq!(
            deal.intervene(BIA, cash_for_street(300_001), LogicalTime(1)),
            Err(ContractError::DifferentSubject)
        );
        generous.gives.cash = cash_for_street(300_001).gives.cash;
        assert!(deal.intervene(BIA, generous, LogicalTime(1)).is_ok());
    }

    #[test]
    fn any_asset_can_be_wanted_but_not_an_empty_grant() {
        let publish = |terms| Negotiation::publish(NegotiationId(1), JOAO, BIA, terms);
        let mut card = Terms::default();
        card.receives.cards.insert(CardId(3));
        assert!(publish(card.clone()).is_ok());
        card.gives.cards.insert(CardId(3));
        assert_eq!(publish(card), Err(ContractError::SamePropertyBothWays));

        let share = |bps| Share {
            property: FIGUEIRAS,
            bps,
        };
        for wrong in [vec![share(0)], vec![share(1), share(2)]] {
            let mut terms = cash_for_street(1);
            terms.gives.shares.extend(wrong);
            assert_eq!(publish(terms), Err(ContractError::InvalidGrant));
        }
    }
}
