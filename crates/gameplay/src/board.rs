use std::fmt;

use sa_domain::{Money, PropertyId};
use serde::{Deserialize, Serialize};

const MAX_SPACES: usize = 40;
const STREETS_PER_NEIGHBORHOOD: usize = 3;

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Neighborhood {
    pub id: String,
    pub name: String,
    pub color: String,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case", deny_unknown_fields)]
pub enum Space {
    Start {
        name: String,
    },
    Street {
        name: String,
        neighborhood: String,
        reference_price: Money,
    },
    Tax {
        name: String,
        amount: Money,
    },
    Refund {
        name: String,
        amount: Money,
    },
    Rest {
        name: String,
    },
}

/// Something a player can own. `PropertyId` is its index in [`Board::properties`].
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Property {
    pub space: usize,
    pub reference_price: Money,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Board {
    pub name: String,
    pub provisional: bool,
    pub neighborhoods: Vec<Neighborhood>,
    pub spaces: Vec<Space>,
    #[serde(skip)]
    properties: Vec<Property>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct BoardError(String);

impl fmt::Display for BoardError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "invalid board: {}", self.0)
    }
}

impl std::error::Error for BoardError {}

impl Board {
    pub fn from_json(json: &str) -> Result<Self, BoardError> {
        let mut board: Self =
            serde_json::from_str(json).map_err(|error| BoardError(error.to_string()))?;
        board.validate().map_err(BoardError)?;
        board.properties = board
            .spaces
            .iter()
            .enumerate()
            .filter_map(|(space, item)| match item {
                Space::Street {
                    reference_price, ..
                } => Some(Property {
                    space,
                    reference_price: *reference_price,
                }),
                _ => None,
            })
            .collect();
        Ok(board)
    }

    #[must_use]
    pub fn properties(&self) -> &[Property] {
        &self.properties
    }

    #[must_use]
    pub fn property_at(&self, space: usize) -> Option<PropertyId> {
        let index = self
            .properties
            .iter()
            .position(|property| property.space == space)?;
        u8::try_from(index).ok().map(PropertyId)
    }

    #[must_use]
    pub fn neighborhood_of(&self, property: PropertyId) -> Option<&str> {
        let space = self.properties.get(property.index())?.space;
        match self.spaces.get(space)? {
            Space::Street { neighborhood, .. } => Some(neighborhood),
            _ => None,
        }
    }

    fn validate(&self) -> Result<(), String> {
        if !(2..=MAX_SPACES).contains(&self.spaces.len()) {
            return Err(format!(
                "expected 2 to {MAX_SPACES} spaces, found {}",
                self.spaces.len()
            ));
        }
        let starts = self
            .spaces
            .iter()
            .filter(|space| matches!(space, Space::Start { .. }));
        if starts.count() != 1 || !matches!(self.spaces[0], Space::Start { .. }) {
            return Err("the only start must be the first space".into());
        }
        for space in &self.spaces {
            if let Space::Street {
                name,
                neighborhood,
                reference_price,
            } = space
            {
                if reference_price.is_zero() {
                    return Err(format!("{name} has no price"));
                }
                if !self
                    .neighborhoods
                    .iter()
                    .any(|item| &item.id == neighborhood)
                {
                    return Err(format!(
                        "{name} points to unknown neighborhood {neighborhood}"
                    ));
                }
            }
        }
        for item in &self.neighborhoods {
            let streets = self.spaces.iter().filter(
                |space| matches!(space, Space::Street { neighborhood, .. } if neighborhood == &item.id),
            );
            let count = streets.count();
            if count != STREETS_PER_NEIGHBORHOOD {
                return Err(format!("{} has {count} streets instead of 3", item.name));
            }
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const PROTOTYPE: &str = include_str!("../../../data/board/prototype.json");

    #[test]
    fn the_shipped_board_is_valid() {
        let board = Board::from_json(PROTOTYPE).unwrap();
        assert_eq!(board.spaces.len(), 12);
        assert_eq!(board.properties().len(), 9);
        assert_eq!(board.property_at(5), Some(PropertyId(3)));
        assert_eq!(board.property_at(0), None);
    }

    #[test]
    fn broken_references_are_rejected() {
        for (from, to) in [
            ("\"neighborhood\": \"azul\"", "\"neighborhood\": \"cinza\""),
            ("\"reference_price\": 15000000", "\"reference_price\": 0"),
            ("\"reference_price\": 15000000", "\"reference_price\": -1"),
            ("\"kind\": \"tax\"", "\"kind\": \"lottery\""),
            ("{ \"kind\": \"start\", \"name\": \"Início\" },", ""),
        ] {
            let broken = PROTOTYPE.replacen(from, to, 1);
            assert_ne!(broken, PROTOTYPE, "nothing replaced for {from}");
            assert!(Board::from_json(&broken).is_err(), "accepted {to}");
        }
    }
}
