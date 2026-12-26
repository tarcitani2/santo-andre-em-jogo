use std::fmt;

use crate::cards::{ChanceCards, check_cards};
use crate::city::{check_events, read_events};
use crate::season::{Season, check_seasons};
use crate::train::{GiftTrain, check_train};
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
    pub gift_train: GiftTrain,
    /// Whether it comes to this match.
    pub train_runs: bool,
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
        let train = include_str!("../../../data/cards/gift_train.json");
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
            gift_train: serde_json::from_str(train).map_err(|error| fail(&error))?,
            train_runs: false,
        };
        let credit = &content.rules.credit;
        credit.check().map_err(|error| fail(&error))?;
        check_train(&content.gift_train).map_err(|error| fail(&error))?;
        check_seasons(&content).map_err(|error| fail(&error))?;
        Ok(content)
    }
}
