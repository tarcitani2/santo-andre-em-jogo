use std::collections::BTreeSet;
use std::fmt;

use sa_domain::{Money, PropertyId};
use serde::{Deserialize, Serialize};

const SPACES: usize = 40;
const STREETS: usize = 24;
const STREETS_PER_NEIGHBORHOOD: usize = 3;
const COMPANIES: usize = 4;

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Neighborhood {
    pub id: String,
    pub name: String,
    pub color: String,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Sector {
    Auto,
    Rail,
    Mall,
    Chemical,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case", deny_unknown_fields)]
pub enum Space {
    Start {
        name: String,
    },
    Street {
        name: String,
        /// Fits on the board.
        short: String,
        neighborhood: String,
        reference_price: Money,
        /// Local colour for the players. Never a rule.
        note: String,
    },
    Company {
        name: String,
        short: String,
        sector: Sector,
        reference_price: Money,
        fare_per_pip: Money,
        note: String,
    },
    Chance {
        name: String,
    },
    CityEvent {
        name: String,
    },
    Jail {
        name: String,
    },
    GoToJail {
        name: String,
    },
    Rest {
        name: String,
    },
    Tax {
        name: String,
        amount: Money,
    },
    Refund {
        name: String,
        amount: Money,
    },
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PropertyKind {
    /// Holds the index of its neighbourhood in [`Board::neighborhoods`].
    Street {
        neighborhood: usize,
    },
    Company {
        sector: Sector,
        fare_per_pip: Money,
    },
}

/// Something a player can own. `PropertyId` is its index in [`Board::properties`].
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Property {
    pub space: usize,
    pub reference_price: Money,
    pub kind: PropertyKind,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Board {
    pub name: String,
    pub provisional: bool,
    /// The spaces go around a rectangle, clockwise from the top left corner.
    pub columns: usize,
    pub rows: usize,
    pub neighborhoods: Vec<Neighborhood>,
    pub spaces: Vec<Space>,
    #[serde(skip)]
    properties: Vec<Property>,
    /// Streets of each neighbourhood.
    #[serde(skip)]
    streets: Vec<Vec<PropertyId>>,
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
        board.properties = board.read_properties().map_err(BoardError)?;
        board.streets = (0..board.neighborhoods.len())
            .map(|index| board.read_streets(index))
            .collect();
        board.validate().map_err(BoardError)?;
        Ok(board)
    }

    #[must_use]
    pub fn properties(&self) -> &[Property] {
        &self.properties
    }

    #[must_use]
    pub fn property_at(&self, space: usize) -> Option<PropertyId> {
        self.find_property(|property| property.space == space)
    }

    #[must_use]
    pub fn company(&self, wanted: Sector) -> Option<PropertyId> {
        self.find_property(
            |property| matches!(property.kind, PropertyKind::Company { sector, .. } if sector == wanted),
        )
    }

    /// Index of the neighbourhood of a street. Companies belong to none.
    #[must_use]
    pub fn neighborhood_of(&self, property: PropertyId) -> Option<usize> {
        match self.properties.get(property.index())?.kind {
            PropertyKind::Street { neighborhood } => Some(neighborhood),
            PropertyKind::Company { .. } => None,
        }
    }

    #[must_use]
    pub fn streets_of(&self, neighborhood: usize) -> &[PropertyId] {
        self.streets.get(neighborhood).map_or(&[], Vec::as_slice)
    }

    /// The only prison, always present in a valid board.
    #[must_use]
    pub fn jail(&self) -> usize {
        self.spaces
            .iter()
            .position(|space| matches!(space, Space::Jail { .. }))
            .unwrap_or_default()
    }

    fn find_property(&self, wanted: impl Fn(&Property) -> bool) -> Option<PropertyId> {
        let index = self.properties.iter().position(wanted)?;
        u8::try_from(index).ok().map(PropertyId)
    }

    fn read_properties(&self) -> Result<Vec<Property>, String> {
        let mut properties = Vec::new();
        for (space, item) in self.spaces.iter().enumerate() {
            let (name, reference_price, kind) = match item {
                Space::Street {
                    name,
                    neighborhood,
                    reference_price,
                    ..
                } => {
                    let index = self
                        .neighborhoods
                        .iter()
                        .position(|it| &it.id == neighborhood);
                    let neighborhood = index.ok_or_else(|| {
                        format!("{name} points to unknown neighborhood {neighborhood}")
                    })?;
                    (
                        name,
                        *reference_price,
                        PropertyKind::Street { neighborhood },
                    )
                }
                Space::Company {
                    name,
                    sector,
                    reference_price,
                    fare_per_pip,
                    ..
                } => {
                    if fare_per_pip.is_zero() {
                        return Err(format!("{name} charges nothing"));
                    }
                    let kind = PropertyKind::Company {
                        sector: *sector,
                        fare_per_pip: *fare_per_pip,
                    };
                    (name, *reference_price, kind)
                }
                _ => continue,
            };
            if reference_price.is_zero() {
                return Err(format!("{name} has no price"));
            }
            properties.push(Property {
                space,
                reference_price,
                kind,
            });
        }
        Ok(properties)
    }

    fn read_streets(&self, neighborhood: usize) -> Vec<PropertyId> {
        (0..)
            .map(PropertyId)
            .take(self.properties.len())
            .filter(|&id| self.neighborhood_of(id) == Some(neighborhood))
            .collect()
    }

    fn validate(&self) -> Result<(), String> {
        self.check_shape()?;
        for (index, item) in self.neighborhoods.iter().enumerate() {
            let count = self.streets_of(index).len();
            if count != STREETS_PER_NEIGHBORHOOD {
                return Err(format!("{} has {count} streets instead of 3", item.name));
            }
        }
        let ids: BTreeSet<_> = self.neighborhoods.iter().map(|item| &item.id).collect();
        if ids.len() != STREETS / STREETS_PER_NEIGHBORHOOD || ids.len() != self.neighborhoods.len()
        {
            return Err("expected 8 different neighborhoods".into());
        }
        let sectors: Vec<Sector> = self
            .properties
            .iter()
            .filter_map(|property| match property.kind {
                PropertyKind::Company { sector, .. } => Some(sector),
                PropertyKind::Street { .. } => None,
            })
            .collect();
        let different: BTreeSet<_> = sectors.iter().collect();
        if sectors.len() != COMPANIES || different.len() != COMPANIES {
            return Err("expected 4 companies of different sectors".into());
        }
        Ok(())
    }

    /// Space count, corners and the spaces that must exist exactly once.
    fn check_shape(&self) -> Result<(), String> {
        let (columns, rows) = (self.columns, self.rows);
        let sides = 2..=SPACES;
        if !sides.contains(&columns)
            || !sides.contains(&rows)
            || 2 * (columns + rows) - 4 != SPACES
            || self.spaces.len() != SPACES
        {
            return Err(format!(
                "expected {SPACES} spaces around the rectangle, found {} for {columns}x{rows}",
                self.spaces.len(),
            ));
        }
        let corners = [
            0,
            columns - 1,
            columns + rows - 2,
            2 * (columns - 1) + rows - 1,
        ];
        for corner in corners {
            if self.properties.iter().any(|it| it.space == corner) {
                return Err(format!("corner {corner} cannot have an owner"));
            }
        }
        let count = |wanted: fn(&Space) -> bool| self.spaces.iter().filter(|it| wanted(it)).count();
        if count(|it| matches!(it, Space::Start { .. })) != 1
            || !matches!(self.spaces[0], Space::Start { .. })
        {
            return Err("the only start must be the first space".into());
        }
        if count(|it| matches!(it, Space::Jail { .. })) != 1
            || count(|it| matches!(it, Space::GoToJail { .. })) != 1
        {
            return Err("expected one jail and one order to go there".into());
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const SHIPPED: &str = include_str!("../../../data/board/santo-andre.json");

    #[test]
    fn the_shipped_board_is_valid() {
        let board = Board::from_json(SHIPPED).unwrap();
        assert_eq!(board.properties().len(), STREETS + COMPANIES);
        assert_eq!((board.jail(), board.property_at(0)), (12, None));
        assert_eq!(board.property_at(5), Some(PropertyId(3)));
        for corner in [0, 12, 20, 32] {
            assert_eq!(board.property_at(corner), None);
        }
        let rail = board.company(Sector::Rail).unwrap();
        assert_eq!(board.properties()[rail.index()].space, 14);
        assert_eq!(board.neighborhood_of(rail), None);
        assert_eq!(
            board.streets_of(0),
            [PropertyId(0), PropertyId(1), PropertyId(2)]
        );
    }

    #[test]
    fn neighborhoods_get_more_expensive_along_the_way() {
        let board = Board::from_json(SHIPPED).unwrap();
        let average = |index| {
            let prices = board
                .streets_of(index)
                .iter()
                .map(|id| board.properties()[id.index()].reference_price.cents());
            prices.sum::<i64>()
        };
        let averages: Vec<_> = (0..board.neighborhoods.len()).map(average).collect();
        assert!(averages.is_sorted(), "{averages:?}");
    }

    #[test]
    fn broken_boards_are_rejected() {
        let mut board: serde_json::Value = serde_json::from_str(SHIPPED).unwrap();
        let pristine = board.clone();
        type Break = fn(&mut serde_json::Value);
        let breaks: [(&str, Break); 10] = [
            ("unknown neighborhood", |it| {
                it["spaces"][1]["neighborhood"] = "lua".into();
            }),
            ("two streets in one, four in another", |it| {
                it["spaces"][1]["neighborhood"] = it["spaces"][5]["neighborhood"].clone();
            }),
            ("free street", |it| {
                it["spaces"][1]["reference_price"] = 0.into();
            }),
            ("negative price", |it| {
                it["spaces"][1]["reference_price"] = (-1).into();
            }),
            ("unknown kind", |it| {
                it["spaces"][39]["kind"] = "lottery".into()
            }),
            ("repeated sector", |it| {
                it["spaces"][8]["sector"] = "rail".into()
            }),
            ("one space missing", |it| {
                it["spaces"].as_array_mut().unwrap().remove(39);
            }),
            ("a street in the corner", |it| {
                it["spaces"].as_array_mut().unwrap().swap(12, 11);
            }),
            ("no jail", |it| it["spaces"][12]["kind"] = "rest".into()),
            ("another shape", |it| it["columns"] = 12.into()),
        ];
        for (what, change) in breaks {
            board.clone_from(&pristine);
            change(&mut board);
            assert!(
                Board::from_json(&board.to_string()).is_err(),
                "accepted: {what}"
            );
        }
        assert!(Board::from_json(&pristine.to_string()).is_ok());
    }
}
