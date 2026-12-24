//! City events in a match: drawing, duration and what they change.

use std::sync::Arc;

use sa_domain::{BasisPoints, PlayerId, PropertyId};

use super::{Building, Debt, Game, Outcome};
use crate::{
    CityEffect, CityEventView, CityView, Duration, GameEvent, PropertyKind, Scope, Sector, Weather,
};

/// An event that still changes prices.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) struct ActiveEvent {
    /// Index in the list of events.
    event: usize,
    /// Index of the only neighbourhood that feels it, if there is one.
    neighborhood: Option<usize>,
    /// The event loses one round each time the turn gets to this seat.
    by: PlayerId,
    /// Absent when it lasts until the end of the match.
    rounds_left: Option<u8>,
}

impl Game {
    pub(super) fn draw_event(&mut self, actor: PlayerId, events: &mut Vec<GameEvent>) -> Outcome {
        let content = Arc::clone(&self.content);
        let drawn = self.event_deck.draw(&mut self.rng);
        let Some((index, event)) = drawn.and_then(|it| Some((it, content.events.get(it)?))) else {
            return Ok(());
        };
        self.event_deck.discard(index);
        let neighborhoods = &content.board.neighborhoods;
        let neighborhood = match &event.effect.scope {
            Scope::City => None,
            Scope::Drawn => {
                let chosen = self.rng.below(neighborhoods.len() as u64);
                usize::try_from(chosen).ok()
            }
            Scope::Only(id) => neighborhoods.iter().position(|item| &item.id == id),
        };
        events.push(GameEvent::CityEvent {
            code: event.code.clone(),
            neighborhood: neighborhood.map(|it| neighborhoods[it].id.clone()),
            weather: event.weather,
        });
        let rounds_left = match event.duration {
            Duration::Instant => return self.fine_top_builders(&event.code, &event.effect, events),
            Duration::Lasting => None,
            Duration::Passing { rounds } => {
                // The same event at the same place starts over instead of adding up.
                self.active_events
                    .retain(|it| (it.event, it.neighborhood) != (index, neighborhood));
                Some(rounds)
            }
        };
        self.active_events.push(ActiveEvent {
            event: index,
            neighborhood,
            by: actor,
            rounds_left,
        });
        Ok(())
    }

    fn fine_top_builders(
        &mut self,
        code: &str,
        effect: &CityEffect,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let Some(fine) = effect.fine_per_level else {
            return Ok(());
        };
        let levels: Vec<(PlayerId, u32)> = self
            .players
            .iter()
            .map(|player| (player.id, self.levels_of(player.id)))
            .collect();
        let top = levels.iter().map(|&(_, count)| count).max().unwrap_or(0);
        for (player, count) in levels {
            if count == 0 || count < top {
                continue;
            }
            let amount = fine.times(count)?;
            events.push(GameEvent::CardEffect {
                player,
                code: code.into(),
                amount: Some(amount),
            });
            self.demand(player, Debt::to(None, amount), events)?;
        }
        Ok(())
    }

    /// The turn got to this seat: what it drew gets closer to the end.
    pub(super) fn age_events(&mut self, seat: PlayerId, events: &mut Vec<GameEvent>) {
        let content = Arc::clone(&self.content);
        self.active_events.retain_mut(|active| {
            let Some(rounds) = active.rounds_left.as_mut().filter(|_| active.by == seat) else {
                return true;
            };
            *rounds = rounds.saturating_sub(1);
            if *rounds == 0
                && let Some(event) = content.events.get(active.event)
            {
                events.push(GameEvent::CityEventEnded {
                    code: event.code.clone(),
                });
            }
            *rounds > 0
        });
    }

    /// Basic rate of the city, per installment.
    #[must_use]
    pub fn interest(&self) -> BasisPoints {
        let rules = &self.content.rules.credit;
        let changes = self.effects().map(|(_, effect)| effect.interest.0);
        let rate = changes.fold(rules.interest.0, i32::saturating_add);
        BasisPoints(rate.clamp(0, rules.max_interest.0))
    }

    pub(super) fn is_closed(&self, wanted: Sector) -> bool {
        self.effects()
            .any(|(_, effect)| effect.closed_sector == Some(wanted))
    }

    /// What the city does to the quote and to the rent of a street with this building.
    pub(super) fn city_adjustments(
        &self,
        property: PropertyId,
        building: Option<Building>,
    ) -> (BasisPoints, BasisPoints) {
        let kind = self.content.board.properties().get(property.index());
        let Some(PropertyKind::Street { neighborhood }) = kind.map(|item| item.kind) else {
            return Default::default();
        };
        let (mut quote, mut rent) = (0_i32, 0_i32);
        for (place, effect) in self.effects() {
            if place.is_some_and(|place| place != neighborhood) {
                continue;
            }
            quote = quote.saturating_add(effect.quote.0);
            let risk = building.map_or(0, |building| effect.works.of(building.kind).0);
            rent = rent.saturating_add(effect.rent.0).saturating_add(risk);
        }
        (BasisPoints(quote), BasisPoints(rent))
    }

    pub(crate) fn city_view(&self) -> CityView {
        let passing = |active: &ActiveEvent| {
            let event = self.content.events.get(active.event)?;
            let view = CityEventView {
                code: event.code.clone(),
                neighborhood: active
                    .neighborhood
                    .map(|index| self.content.board.neighborhoods[index].id.clone()),
                rounds_left: active.rounds_left?,
            };
            Some((event.weather, view))
        };
        let (weather, events): (Vec<Weather>, Vec<CityEventView>) =
            self.active_events.iter().filter_map(passing).unzip();
        let latest = weather.into_iter().rfind(|it| *it != Weather::Clear);
        CityView {
            weather: latest.unwrap_or_default(),
            events,
        }
    }

    /// Effects in force, with the neighbourhood that feels each one.
    fn effects(&self) -> impl Iterator<Item = (Option<usize>, &CityEffect)> {
        self.active_events.iter().filter_map(|active| {
            let event = self.content.events.get(active.event)?;
            Some((active.neighborhood, &event.effect))
        })
    }
}
