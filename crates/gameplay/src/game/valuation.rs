//! What each property is worth and charges right now. Computed on demand from the whole
//! state, so no order of updates can change a price.

use sa_domain::{BasisPoints, Dice, Money, PlayerId, PropertyId};
use sa_economy::{factor, quote, rent};

use super::{Building, Game};
use crate::{AdvantageEffect, CardKind, PropertyKind, SabotageEffect, StreetEffect, WorksEffect};

impl Game {
    #[must_use]
    pub fn quote(&self, property: PropertyId) -> Money {
        self.quote_with(property, self.building(property))
    }

    /// Price of a visit to a street, or of each pip of the dice at a company.
    #[must_use]
    pub fn rent(&self, property: PropertyId) -> Money {
        self.rent_with(property, self.building(property))
    }

    /// The rent if the street had this building instead of its own.
    pub(super) fn rent_with(&self, property: PropertyId, building: Option<Building>) -> Money {
        let Some(item) = self.content.board.properties().get(property.index()) else {
            return Money::ZERO;
        };
        match item.kind {
            PropertyKind::Street { .. } => {
                if self.street_effects(property).any(|it| it.waives_rent) {
                    return Money::ZERO;
                }
                let works = self.per_level(building, |effect| effect.rent);
                let cards = self.street_effects(property).map(|effect| effect.rent);
                let (_, city) = self.city_adjustments(property, building);
                let factors = [
                    self.content.rules.rent_rate,
                    factor(works),
                    factor(cards.chain([city])),
                ];
                rent(self.quote_with(property, building), &factors)
            }
            PropertyKind::Company { sector, .. } if self.is_closed(sector) => Ok(Money::ZERO),
            PropertyKind::Company { fare_per_pip, .. } => {
                let owner = self.title(property).ok().and_then(|title| title.owner);
                fare_per_pip.times(owner.map_or(1, |owner| self.companies_of(owner)))
            }
        }
        .unwrap_or(Money::MAX)
    }

    fn quote_with(&self, property: PropertyId, building: Option<Building>) -> Money {
        let Some(item) = self.content.board.properties().get(property.index()) else {
            return Money::ZERO;
        };
        let neighbors = self
            .neighbors_of(property)
            .filter_map(|street| self.per_level(self.building(street), |effect| effect.neighbors));
        let own = self.per_level(building, |effect| effect.quote);
        let cards = self.street_effects(property).map(|effect| effect.quote);
        let (city, _) = self.city_adjustments(property, building);
        let adjustments = neighbors
            .chain(own)
            .chain(cards)
            .chain([city, self.inflation()]);
        quote(item.reference_price, adjustments).unwrap_or(Money::MAX)
    }

    /// What a visitor owes. `dice` brought the visitor here and matters only for companies.
    pub(super) fn visit_price(&self, property: PropertyId, dice: Option<Dice>) -> Money {
        let rent = self.rent(property);
        if self.content.board.neighborhood_of(property).is_some() {
            return rent;
        }
        let pips: u8 = dice.unwrap_or_default().iter().sum();
        rent.times(u32::from(pips)).unwrap_or(Money::MAX)
    }

    pub(super) fn is_halted(&self, property: PropertyId) -> bool {
        self.street_effects(property)
            .any(|effect| effect.halts_works)
    }

    /// Cards that act on a street now.
    fn street_effects(&self, property: PropertyId) -> impl Iterator<Item = StreetEffect> {
        let marks = self.title(property).map_or(&[][..], |title| &title.marks);
        marks
            .iter()
            .filter_map(|mark| match self.content.chance.get(mark.card)?.kind {
                CardKind::Sabotage(SabotageEffect::Street(effect))
                | CardKind::Advantage(AdvantageEffect::Street(effect)) => Some(effect),
                _ => None,
            })
    }

    fn companies_of(&self, owner: PlayerId) -> u32 {
        let companies = self.property_ids().zip(&self.titles).filter(|(id, title)| {
            title.owner == Some(owner) && self.content.board.neighborhood_of(*id).is_none()
        });
        u32::try_from(companies.count()).unwrap_or(u32::MAX)
    }

    fn inflation(&self) -> BasisPoints {
        let rounds = self.round.saturating_sub(1);
        times(self.content.rules.inflation_per_round, rounds)
    }

    /// One of the effects of a building, added up over its levels.
    fn per_level(
        &self,
        building: Option<Building>,
        pick: impl Fn(WorksEffect) -> BasisPoints,
    ) -> Option<BasisPoints> {
        let building = building?;
        let effect = self.content.rules.works.effect(building.kind);
        Some(times(pick(effect), u32::from(building.level)))
    }

    fn building(&self, property: PropertyId) -> Option<Building> {
        self.title(property).ok()?.building
    }
}

fn times(each: BasisPoints, count: u32) -> BasisPoints {
    BasisPoints(
        each.0
            .saturating_mul(i32::try_from(count).unwrap_or(i32::MAX)),
    )
}
