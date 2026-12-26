//! Holidays of the year. Each one adds its own cards and city event to the decks of a match.
//!
//! The rules never read a clock: whoever opens the room says which day it is.

use std::collections::BTreeSet;

use serde::Deserialize;

use crate::{ChanceCard, CityEvent, Content, ContentError};

/// A day of the civil calendar.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Day {
    pub year: u16,
    pub month: u8,
    pub day: u8,
}

/// When the season happens, first and last day included.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize)]
#[serde(untagged, deny_unknown_fields)]
pub(crate) enum When {
    /// `[month, day]`. It may cross into the next year.
    Fixed { from: (u8, u8), to: (u8, u8) },
    /// Days counted from Easter Sunday.
    Moving { easter: (i32, i32) },
}

#[derive(Clone, Debug, PartialEq, Eq, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Season {
    pub code: String,
    when: When,
    pub cards: Vec<ChanceCard>,
    pub event: CityEvent,
}

impl When {
    pub(crate) fn includes(self, today: Day) -> bool {
        match self {
            Self::Fixed { from, to } => {
                let date = (today.month, today.day);
                if from <= to {
                    (from..=to).contains(&date)
                } else {
                    date >= from || date <= to
                }
            }
            Self::Moving { easter: (from, to) } => {
                let distance = day_of_year(today) - day_of_year(easter(today.year));
                (from..=to).contains(&distance)
            }
        }
    }
}

/// The season of this day for a screen with no match behind it.
#[must_use]
pub fn season_of(today: Day) -> Option<String> {
    let content = Content::embedded().ok()?;
    content.season_on(today).map(str::to_owned)
}

impl Content {
    /// The season of this day. When two overlap, the first of the file wins.
    #[must_use]
    pub fn season_on(&self, today: Day) -> Option<&str> {
        let season = self
            .seasons
            .iter()
            .find(|season| season.when.includes(today))?;
        Some(&season.code)
    }

    /// The same content with the cards and the event of one season in the decks.
    pub fn in_season(&self, code: &str) -> Result<Self, ContentError> {
        let season = self.seasons.iter().find(|season| season.code == code);
        let season = season.ok_or_else(|| ContentError::new(&format!("unknown season {code}")))?;
        let mut content = self.clone();
        content.add(season);
        content.season = Some(season.code.clone());
        Ok(content)
    }

    /// Every holiday at once, for whoever is testing.
    #[must_use]
    pub fn in_every_season(&self) -> Self {
        let mut content = self.clone();
        for season in &self.seasons {
            content.add(season);
        }
        content.with_train()
    }

    fn add(&mut self, season: &Season) {
        self.chance = self.chance.with(&season.cards);
        self.events.push(season.event.clone());
    }
}

/// Everything that the decks could ever hold has a code of its own.
pub(crate) fn check_seasons(content: &Content) -> Result<(), String> {
    let mut codes: BTreeSet<&str> = content.events.iter().map(|it| it.code.as_str()).collect();
    codes.extend(content.chance.codes());
    let mut names = BTreeSet::new();
    for season in &content.seasons {
        if !names.insert(&season.code) || season.cards.is_empty() {
            return Err(format!("season {} is repeated or empty", season.code));
        }
        let cards = season.cards.iter().map(|card| card.code.as_str());
        for code in cards.chain([season.event.code.as_str()]) {
            if !codes.insert(code) {
                return Err(format!("{code} appears twice"));
            }
        }
    }
    Ok(())
}

const fn is_leap(year: u16) -> bool {
    year.is_multiple_of(4) && (!year.is_multiple_of(100) || year.is_multiple_of(400))
}

fn day_of_year(date: Day) -> i32 {
    const BEFORE: [i32; 12] = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
    let month = usize::from(date.month.clamp(1, 12)) - 1;
    let leap = i32::from(month > 1 && is_leap(date.year));
    BEFORE[month] + leap + i32::from(date.day)
}

/// Easter Sunday, by the anonymous Gregorian algorithm.
fn easter(year: u16) -> Day {
    let y = u32::from(year);
    let (a, b, c) = (y % 19, y / 100, y % 100);
    let g = (8 * b + 13) / 25;
    let h = (19 * a + b - b / 4 - g + 15) % 30;
    let l = (32 + 2 * (b % 4) + 2 * (c / 4) - h - c % 4) % 7;
    let m = (a + 11 * h + 22 * l) / 451;
    let n = h + l - 7 * m + 114;
    Day {
        year,
        month: u8::try_from(n / 31).unwrap_or(4),
        day: u8::try_from(n % 31 + 1).unwrap_or(1),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const fn day(year: u16, month: u8, day: u8) -> Day {
        Day { year, month, day }
    }

    #[test]
    fn easter_falls_on_the_known_dates() {
        for expected in [
            day(2024, 3, 31),
            day(2025, 4, 20),
            day(2026, 4, 5),
            day(2027, 3, 28),
            day(2038, 4, 25),
        ] {
            assert_eq!(easter(expected.year), expected);
        }
    }

    #[test]
    fn every_national_holiday_has_its_season() {
        let content = Content::embedded().unwrap();
        for (today, season) in [
            (day(2027, 1, 1), "ano_novo"),
            (day(2026, 12, 31), "ano_novo"),
            (day(2027, 2, 9), "carnaval"),
            (day(2028, 2, 29), "carnaval"),
            (day(2027, 3, 26), "pascoa"),
            (day(2027, 4, 21), "tiradentes"),
            (day(2027, 5, 1), "dia_do_trabalho"),
            (day(2027, 5, 27), "corpus_christi"),
            (day(2027, 9, 7), "independencia"),
            (day(2027, 10, 12), "padroeira"),
            (day(2027, 11, 2), "finados"),
            (day(2027, 11, 15), "republica"),
            (day(2027, 11, 20), "consciencia_negra"),
            (day(2026, 12, 25), "natal"),
            (day(2027, 4, 8), "aniversario_da_cidade"),
            (day(2027, 6, 24), "festa_junina"),
        ] {
            assert_eq!(content.season_on(today), Some(season), "{today:?}");
        }
        assert_eq!(content.season_on(day(2027, 8, 10)), None);
    }

    /// No holiday borrows from another one.
    #[test]
    fn every_season_has_its_own_things_and_song() {
        let greetings = include_str!("../../../client/scripts/text/season_text.gd");
        let songs = include_str!("../../../client/scripts/audio/music.gd");
        let art = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../client/art/season");
        let mut seen = BTreeSet::new();
        for season in &Content::embedded().unwrap().seasons {
            assert!(greetings.contains(&format!("\"{}\":", season.code)));
            assert!(songs.contains(&format!("\"{}\": Vector2(", season.code)));
            let song = art.join(format!("../../sounds/music/epocas/{}.ogg", season.code));
            assert!(song.exists(), "missing {}", song.display());
            for piece in ["canto", "a", "b", "brasao", "borda"] {
                let path = art.join(&season.code).join(format!("{piece}.svg"));
                let picture = std::fs::read_to_string(&path);
                assert!(picture.is_ok(), "missing {}", path.display());
                assert!(seen.insert(picture.unwrap()), "copied {}", path.display());
            }
        }
    }

    #[test]
    fn a_season_adds_its_cards_and_changes_nothing_else() {
        let base = Content::embedded().unwrap();
        let client_cards = include_str!("../../../client/scripts/match/cards.gd");
        for season in &base.seasons {
            let content = base.in_season(&season.code).unwrap();
            let extra: usize = season.cards.iter().map(|it| usize::from(it.copies)).sum();
            let count = |content: &Content| content.chance.ids().count();
            assert_eq!(count(&content), count(&base) + extra);
            assert_eq!(content.events.len(), base.events.len() + 1);
            // The usual cards keep their identifiers.
            for id in base.chance.ids() {
                assert_eq!(content.chance.get(id), base.chance.get(id));
            }
            let codes = season.cards.iter().map(|it| &it.code);
            for code in codes.chain([&season.event.code]) {
                assert!(
                    client_cards.contains(&format!("\"{code}\": Face.new(")),
                    "missing in client/scripts/match/cards.gd: {code}"
                );
            }
        }
        assert!(base.in_season("dia_do_saci").is_err());
    }
}
