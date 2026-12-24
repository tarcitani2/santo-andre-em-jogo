use std::fmt;

use crate::{Board, Rules};

/// Everything a match reads and never changes: the board and the numbers.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Content {
    pub board: Board,
    pub rules: Rules,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ContentError(String);

impl fmt::Display for ContentError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "invalid data: {}", self.0)
    }
}

impl std::error::Error for ContentError {}

impl Content {
    /// The files of `data/`, built into the binary: one file to ship.
    pub fn embedded() -> Result<Self, ContentError> {
        let fail = |error: &dyn fmt::Display| ContentError(error.to_string());
        let board = include_str!("../../../data/board/santo-andre.json");
        let rules = include_str!("../../../data/economy/rules.json");
        Ok(Self {
            board: Board::from_json(board).map_err(|error| fail(&error))?,
            rules: serde_json::from_str(rules).map_err(|error| fail(&error))?,
        })
    }
}
