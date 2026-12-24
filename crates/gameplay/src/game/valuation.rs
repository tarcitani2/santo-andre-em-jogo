//! What each property is worth and charges right now. Computed on demand from the whole
//! state, so no order of updates can change a price.

use sa_domain::{BasisPoints, Dice, Money, PlayerId, PropertyId};
use sa_economy::{quote, rent};

use super::Game;
use crate::PropertyKind;

impl Game {
    #[must_use]
    pub fn quote(&self, property: PropertyId) -> Money {
        let Some(item) = self.content.board.properties().get(property.index()) else {
            return Money::ZERO;
        };
        quote(item.reference_price, [self.inflation()]).unwrap_or(Money::MAX)
    }

    /// Price of a visit to a street, or of each pip of the dice at a company.
    #[must_use]
    pub fn rent(&self, property: PropertyId) -> Money {
        let Some(item) = self.content.board.properties().get(property.index()) else {
            return Money::ZERO;
        };
        match item.kind {
            PropertyKind::Street { .. } => {
                rent(self.quote(property), &[self.content.rules.rent_rate])
            }
            PropertyKind::Company { fare_per_pip, .. } => {
                let owner = self.title(property).ok().and_then(|title| title.owner);
                fare_per_pip.times(owner.map_or(1, |owner| self.companies_of(owner)))
            }
        }
        .unwrap_or(Money::MAX)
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

    fn companies_of(&self, owner: PlayerId) -> u32 {
        let companies = self.property_ids().zip(&self.titles).filter(|(id, title)| {
            title.owner == Some(owner) && self.content.board.neighborhood_of(*id).is_none()
        });
        u32::try_from(companies.count()).unwrap_or(u32::MAX)
    }

    fn inflation(&self) -> BasisPoints {
        let rounds = i32::try_from(self.round.saturating_sub(1)).unwrap_or(i32::MAX);
        BasisPoints(
            self.content
                .rules
                .inflation_per_round
                .0
                .saturating_mul(rounds),
        )
    }
}
