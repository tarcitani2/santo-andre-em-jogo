use std::fmt;

use crate::cards::{ChanceCards, check_cards};
use crate::city::{check_events, read_events};
use crate::season::{Season, check_seasons};
use crate::{Board, CityEvent, Rules};

/// Everything a match reads and never changes: the board, the numbers and the cards.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Content {
    pub board: Board,
    pub rules: Rules,
    pub chance: ChanceCards,
    pub events: Vec<CityEvent>,
    /// Every holiday of the year.
    pub seasons: Vec<Season>,
    /// The one whose cards are in the decks.
    pub season: Option<String>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ContentError(String);

impl ContentError {
    pub(crate) fn new(error: &dyn fmt::Display) -> Self {
        Self(error.to_string())
    }
}

impl fmt::Display for ContentError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "invalid data: {}", self.0)
    }
}

impl std::error::Error for ContentError {}

impl Content {
    /// The files of `data/`, built into the binary: one file to ship.
    pub fn embedded() -> Result<Self, ContentError> {
        let fail = ContentError::new;
        let board = include_str!("../../../data/board/santo-andre.json");
        let rules = include_str!("../../../data/economy/rules.json");
        let chance = include_str!("../../../data/cards/chance.json");
        let events = include_str!("../../../data/cards/city_events.json");
        let seasons = include_str!("../../../data/cards/seasons.json");
        let board = Board::from_json(board).map_err(|error| fail(&error))?;
        let seasons: Vec<Season> = serde_json::from_str(seasons).map_err(|error| fail(&error))?;
        for season in &seasons {
            check_events(std::slice::from_ref(&season.event), &board).map_err(|it| fail(&it))?;
            check_cards(&season.cards).map_err(|it| fail(&it))?;
        }
        let content = Self {
            events: read_events(events, &board).map_err(|error| fail(&error))?,
            board,
            rules: serde_json::from_str(rules).map_err(|error| fail(&error))?,
            chance: ChanceCards::from_json(chance).map_err(|error| fail(&error))?,
            seasons,
            season: None,
        };
        check_seasons(&content).map_err(|error| fail(&error))?;
        Ok(content)
    }
}
