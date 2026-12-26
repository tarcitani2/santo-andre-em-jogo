//! Events that act on the whole city. The client knows the codes and their texts.

use std::collections::BTreeSet;

use sa_domain::{BasisPoints, Money};
use serde::{Deserialize, Serialize};

use crate::{Board, Sector, WorksKind};

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct CityEvent {
    pub code: String,
    pub copies: u8,
    pub weather: Weather,
    #[serde(flatten)]
    pub duration: Duration,
    pub effect: CityEffect,
}

/// Only scenery: money changes because of [`CityEffect`].
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Weather {
    #[default]
    Clear,
    Rain,
    Storm,
    Fog,
    Blackout,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum Duration {
    /// Lasts until the turn comes back `rounds` times to whoever drew it.
    Passing {
        rounds: u8,
    },
    /// Until the end of the match.
    Lasting,
    Instant,
}

#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct CityEffect {
    pub scope: Scope,
    pub quote: BasisPoints,
    pub rent: BasisPoints,
    /// Extra change in the rent of streets with each kind of building.
    pub works: WorksRisk,
    /// Change in the basic rate of the city.
    pub interest: BasisPoints,
    /// The company of this sector charges nothing.
    pub closed_sector: Option<Sector>,
    /// Paid by whoever has the most levels built. In a tie, everybody in it pays.
    pub fine_per_level: Option<Money>,
}

/// Which streets feel the event.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Scope {
    #[default]
    City,
    /// One neighbourhood, chosen when the event happens.
    Drawn,
    Only(String),
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct WorksRisk {
    pub residential: BasisPoints,
    pub commercial: BasisPoints,
    pub industrial: BasisPoints,
    pub entertainment: BasisPoints,
}

impl WorksRisk {
    #[must_use]
    pub const fn of(&self, kind: WorksKind) -> BasisPoints {
        match kind {
            WorksKind::Residential => self.residential,
            WorksKind::Commercial => self.commercial,
            WorksKind::Industrial => self.industrial,
            WorksKind::Entertainment => self.entertainment,
        }
    }
}

pub(crate) fn read_events(json: &str, board: &Board) -> Result<Vec<CityEvent>, String> {
    let events: Vec<CityEvent> = serde_json::from_str(json).map_err(|error| error.to_string())?;
    check_events(&events, board)?;
    Ok(events)
}

pub(crate) fn check_events(events: &[CityEvent], board: &Board) -> Result<(), String> {
    let codes: BTreeSet<_> = events.iter().map(|event| &event.code).collect();
    if codes.len() != events.len() {
        return Err("two events have the same code".into());
    }
    for CityEvent {
        code,
        copies,
        weather,
        duration,
        effect,
    } in events
    {
        if *copies == 0 || *duration == (Duration::Passing { rounds: 0 }) {
            return Err(format!("{code} would never happen"));
        }
        if !matches!(duration, Duration::Passing { .. }) && *weather != Weather::Clear {
            return Err(format!("{code} has no duration to hold its weather"));
        }
        if let Scope::Only(id) = &effect.scope
            && board.neighborhoods.iter().all(|item| &item.id != id)
        {
            return Err(format!("{code} points to unknown neighborhood {id}"));
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::Content;

    const SHIPPED: &str = include_str!("../../../data/cards/city_events.json");

    #[test]
    fn the_deck_has_every_code_the_client_translates() {
        let events = Content::embedded().unwrap().events;
        let codes: BTreeSet<&str> = events.iter().map(|it| it.code.as_str()).collect();
        let expected = [
            "apagao",
            "enchente",
            "festival_de_inverno",
            "greve_dos_trens",
            "corredor_novo",
            "crise_industrial",
            "alta_dos_juros",
            "queda_dos_juros",
            "operacao_fiscal",
            "feirao_da_casa_propria",
        ];
        assert_eq!(codes, BTreeSet::from(expected));
    }

    #[test]
    fn broken_events_are_rejected() {
        let board = Content::embedded().unwrap().board;
        for (from, to) in [
            ("\"copies\": 2", "\"copies\": 0"),
            ("\"rounds\": 1", "\"rounds\": 0"),
            ("\"paranapiacaba\"", "\"lua\""),
            ("\"interest\"", "\"interests\""),
            ("\"kind\": \"passing\"", "\"kind\": \"eternal\""),
            ("\"kind\": \"passing\"", "\"kind\": \"lasting\""),
            ("\"enchente\"", "\"apagao\""),
        ] {
            let broken = SHIPPED.replacen(from, to, 1);
            assert_ne!(broken, SHIPPED, "nothing replaced for {from}");
            assert!(read_events(&broken, &board).is_err(), "accepted {to}");
        }
    }
}
