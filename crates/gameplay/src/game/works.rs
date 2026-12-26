//! Works on the streets and the permits that neighbours give.

use sa_domain::{Money, MoneyError, PlayerId, PropertyId, RequestId};
use sa_economy::Account;
use serde::{Deserialize, Serialize};

use super::talks::Subject;
use super::{Game, MAX_OPEN_PROPOSALS, Outcome, Phase, Title};
use crate::{BuildOption, GameEvent, PermitRequest, RuleError, WorksKind};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Building {
    pub kind: WorksKind,
    pub level: u8,
}

const fn permit_subject(request: &PermitRequest) -> Subject {
    Subject::Permit {
        property: request.property,
        fee: request.fee,
        pass: request.pass,
    }
}

impl Game {
    pub(super) fn build(
        &mut self,
        actor: PlayerId,
        property: PropertyId,
        kind: WorksKind,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        self.check_management(actor)?;
        self.check_build(actor, property)?;
        let current = self.title(property)?.building;
        if current.is_some_and(|building| building.kind != kind) {
            return Err(RuleError::OtherBuildingKind.into());
        }
        self.pay(
            Account::Player(actor),
            Account::Bank,
            self.level_cost(property),
        )?;
        let level = current.map_or(1, |building| building.level + 1);
        self.title_mut(property)?.building = Some(Building { kind, level });
        self.has_built = true;
        events.push(GameEvent::BuildingRaised {
            player: actor,
            property,
            kind,
            level,
        });
        Ok(())
    }

    /// Demolishes one level. Allowed at any moment of one's own turn, to raise money.
    pub(super) fn sell_building(
        &mut self,
        actor: PlayerId,
        property: PropertyId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        self.check_turn(actor)?;
        self.check_free(actor)?;
        self.check_owner(actor, property)?;
        let building = self
            .title(property)?
            .building
            .ok_or(RuleError::NoBuilding)?;
        self.check_not_tied(|terms| terms.mentions(property))?;
        let refund = self.level_refund(property);
        self.pay(Account::Bank, Account::Player(actor), refund)?;
        let level = building.level - 1;
        self.title_mut(property)?.building = (level > 0).then_some(Building { level, ..building });
        events.push(GameEvent::BuildingSold {
            player: actor,
            property,
            level,
        });
        // Whoever made an offer wanted the street as it was.
        self.void_offers_about(property, events);
        Ok(())
    }

    pub(super) fn request_permit(
        &mut self,
        request: PermitRequest,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        self.check_owner(request.from, request.property)?;
        self.check_permit_request(&request)?;
        if self.balance(request.from) < request.fee {
            return Err(MoneyError::Insufficient.into());
        }
        // One signature covers everything the neighbour has there, so asking the same person again
        // replaces the previous request, whatever the street it named.
        let signer = self.owner_of(request.neighbor);
        if let Some(signer) = signer {
            let about = permit_subject(&request);
            self.check_not_refused(request.from, signer, &about)?;
        }
        self.count_proposal(request.from)?;
        let mut waiting = std::mem::take(&mut self.permit_requests);
        waiting.retain(|item| {
            item.property != request.property || self.owner_of(item.neighbor) != signer
        });
        self.permit_requests = waiting;
        let mine = self
            .permit_requests
            .iter()
            .filter(|item| item.from == request.from);
        if mine.count() >= MAX_OPEN_PROPOSALS {
            return Err(RuleError::TooManyOffers.into());
        }
        events.push(GameEvent::PermitRequested {
            request: request.id,
            from: request.from,
            property: request.property,
            neighbor: request.neighbor,
            fee: request.fee,
        });
        self.permit_requests.push(request);
        Ok(())
    }

    /// The neighbour cannot take it back, but it ends when any of the two streets is sold. The
    /// works that are already there stay.
    pub(super) fn answer_permit(
        &mut self,
        actor: PlayerId,
        id: RequestId,
        accept: bool,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let request = self
            .permit_requests
            .iter()
            .find(|item| item.id == id)
            .cloned()
            .ok_or(RuleError::UnknownProposal)?;
        self.check_owner(actor, request.neighbor)?;
        self.permit_requests.retain(|item| item.id != id);
        if accept {
            let (from, to) = (Account::Player(request.from), Account::Player(actor));
            if self.pay(from, to, request.fee).is_err() {
                events.push(GameEvent::PermitExpired { request: id });
                return Ok(());
            }
            // One signature covers every street this owner has in the neighbourhood.
            let covered: Vec<PropertyId> = self
                .neighbors_of(request.property)
                .filter(|&street| self.check_owner(actor, street).is_ok())
                .collect();
            self.title_mut(request.property)?.permits.extend(covered);
            if let Some(pass) = request.pass {
                let passes = &mut self.title_mut(pass.property)?.passes;
                let visits = passes.entry(actor).or_default();
                *visits = visits.saturating_add(pass.visits);
                // Whoever wanted that street did not know about the new guest.
                self.void_offers_about(pass.property, events);
            }
        }
        if !accept {
            self.note_refusal(request.from, actor, permit_subject(&request));
        }
        events.push(GameEvent::PermitAnswered {
            request: id,
            by: actor,
            property: request.property,
            accepted: accept,
        });
        Ok(())
    }

    /// Withdraws requests that lost a side or are no longer needed.
    pub(super) fn drop_broken_requests(&mut self, events: &mut Vec<GameEvent>) {
        let (valid, broken) = std::mem::take(&mut self.permit_requests)
            .into_iter()
            .partition(|request| {
                self.check_owner(request.from, request.property).is_ok()
                    && self.check_permit_request(request).is_ok()
            });
        self.permit_requests = valid;
        events.extend(
            broken
                .into_iter()
                .map(|PermitRequest { id: request, .. }| GameEvent::PermitExpired { request }),
        );
    }

    /// Whether this player could add a level here now, apart from the cost and the moment.
    pub(super) fn check_build(
        &self,
        player: PlayerId,
        property: PropertyId,
    ) -> Result<(), RuleError> {
        self.check_owner(player, property)?;
        self.check_free(player)?;
        self.check_street(property)?;
        let title = self.title(property)?;
        let level = title.building.map_or(0, |building| building.level);
        if level >= self.content.rules.works.max_level {
            return Err(RuleError::MaxLevel);
        }
        if self.has_built {
            return Err(RuleError::AlreadyBuilt);
        }
        if !self.is_visiting(property) {
            return Err(RuleError::NotOnTheStreet);
        }
        if self.is_halted(property) {
            return Err(RuleError::WorksHalted);
        }
        if self.missing_permits(player, property).next().is_some() {
            return Err(RuleError::MissingPermit);
        }
        Ok(())
    }

    /// Whether the player in turn stopped, in this turn, on a street that was already theirs.
    /// The visit that buys a street never counts, nor does standing there since another turn.
    fn is_visiting(&self, property: PropertyId) -> bool {
        self.visiting == Some(property)
    }

    /// Every level this player could add here now, with exact numbers to confirm.
    pub(crate) fn build_options(&self, player: PlayerId, property: PropertyId) -> Vec<BuildOption> {
        if self.check_build(player, property).is_err() {
            return Vec::new();
        }
        let current = self.title(property).ok().and_then(|title| title.building);
        WorksKind::ALL
            .into_iter()
            .filter(|&kind| current.is_none_or(|building| building.kind == kind))
            .map(|kind| {
                let level = current.map_or(1, |building| building.level + 1);
                BuildOption {
                    kind,
                    level,
                    cost: self.level_cost(property),
                    rent: self.rent_with(property, Some(Building { kind, level })),
                }
            })
            .collect()
    }

    /// Streets whose owners still have to allow works here. Land that still belongs to the
    /// bank forbids nothing.
    pub(crate) fn missing_permits(
        &self,
        player: PlayerId,
        property: PropertyId,
    ) -> impl Iterator<Item = PropertyId> {
        self.neighbors_of(property).filter(move |&street| {
            let owner = self.title(street).ok().and_then(|it| it.owner);
            let allowed = |title: &Title| title.permits.contains(&street);
            owner.is_some_and(|owner| owner != player) && !self.title(property).is_ok_and(allowed)
        })
    }

    pub(super) fn level_cost(&self, property: PropertyId) -> Money {
        let reference = self
            .content
            .board
            .properties()
            .get(property.index())
            .map_or(Money::ZERO, |item| item.reference_price);
        reference
            .scale(self.content.rules.works.cost)
            .unwrap_or(Money::MAX)
    }

    /// What the bank pays back for one level.
    pub(super) fn level_refund(&self, property: PropertyId) -> Money {
        self.level_cost(property)
            .scale(self.content.rules.works.resale)
            .unwrap_or(Money::ZERO)
    }

    pub(super) fn neighbors_of(&self, property: PropertyId) -> impl Iterator<Item = PropertyId> {
        let board = &self.content.board;
        board
            .neighborhood_of(property)
            .into_iter()
            .flat_map(|neighborhood| board.streets_of(neighborhood))
            .copied()
            .filter(move |&street| street != property)
    }

    /// Building and playing cards happen before rolling or before passing the turn.
    pub(super) fn check_management(&self, actor: PlayerId) -> Result<(), RuleError> {
        self.check_turn(actor)?;
        match self.phase {
            Phase::AwaitingRoll | Phase::AwaitingEndTurn => Ok(()),
            _ => Err(RuleError::WrongPhase),
        }
    }

    pub(super) fn check_owner(
        &self,
        player: PlayerId,
        property: PropertyId,
    ) -> Result<(), RuleError> {
        if self.title(property)?.owner == Some(player) {
            Ok(())
        } else {
            Err(RuleError::NotYourProperty)
        }
    }

    pub(super) fn check_street(&self, property: PropertyId) -> Result<(), RuleError> {
        match self.content.board.neighborhood_of(property) {
            Some(_) => Ok(()),
            None => Err(RuleError::NotAStreet),
        }
    }

    /// The neighbour must be someone else's street that has not signed yet, and whoever asks must
    /// still be able to give what was offered.
    fn check_permit_request(&self, request: &PermitRequest) -> Result<(), RuleError> {
        if let Some(pass) = request.pass {
            if pass.visits == 0 {
                return Err(RuleError::InvalidAmount);
            }
            self.check_owner(request.from, pass.property)?;
            self.check_unmortgaged(pass.property)?;
        }
        let title = self.title(request.property)?;
        let owner = self.title(request.neighbor)?.owner;
        let is_neighbor = self
            .neighbors_of(request.property)
            .any(|street| street == request.neighbor);
        if is_neighbor
            && owner.is_some_and(|owner| owner != request.from)
            && !title.permits.contains(&request.neighbor)
        {
            Ok(())
        } else {
            Err(RuleError::InvalidNeighbor)
        }
    }
}
