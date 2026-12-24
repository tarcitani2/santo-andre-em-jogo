//! What each card of `data/cards/` does. The client knows the codes and their texts.

use std::collections::BTreeSet;

use sa_domain::{BasisPoints, CardId, Money};
use serde::{Deserialize, Serialize};

use crate::Sector;

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct ChanceCard {
    pub code: String,
    pub copies: u8,
    #[serde(flatten)]
    pub kind: CardKind,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", content = "effect", rename_all = "snake_case")]
pub enum CardKind {
    /// Resolved in public as soon as it is drawn. The others go to the hand, in secret.
    Immediate(ImmediateEffect),
    Defense(DefenseEffect),
    Sabotage(SabotageEffect),
    Advantage(AdvantageEffect),
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case", deny_unknown_fields)]
pub enum ImmediateEffect {
    Receive {
        amount: Money,
    },
    Pay {
        amount: Money,
    },
    PayEach {
        amount: Money,
    },
    ReceiveFromEach {
        amount: Money,
    },
    PayPerLevel {
        amount: Money,
    },
    GoToCompany {
        sector: Sector,
    },
    GoToStart,
    GoToJail,
    /// Backwards when negative, and then without salary.
    Walk {
        steps: i8,
    },
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case", deny_unknown_fields)]
pub enum DefenseEffect {
    BlockSabotage,
    LeaveJail,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case", deny_unknown_fields)]
pub enum SabotageEffect {
    Street(StreetEffect),
    /// The owner pays for each level of the building on the street.
    FinePerLevel {
        amount: Money,
    },
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case", deny_unknown_fields)]
pub enum AdvantageEffect {
    Street(StreetEffect),
    /// The next rent of whoever played it costs nothing.
    FreeRent,
}

/// Lasts until the turn comes back `rounds` times to whoever caused it.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct StreetEffect {
    pub rounds: u8,
    #[serde(default)]
    pub quote: BasisPoints,
    #[serde(default)]
    pub rent: BasisPoints,
    #[serde(default)]
    pub waives_rent: bool,
    #[serde(default)]
    pub halts_works: bool,
}

/// The cards of the deck. Each copy is a [`CardId`], in the order of the file, so an
/// identifier tells which card it is: never send one that its holder did not show.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ChanceCards(Vec<ChanceCard>);

impl ChanceCards {
    pub fn from_json(json: &str) -> Result<Self, String> {
        let cards: Vec<ChanceCard> =
            serde_json::from_str(json).map_err(|error| error.to_string())?;
        let codes: BTreeSet<_> = cards.iter().map(|card| &card.code).collect();
        if codes.len() != cards.len() {
            return Err("two cards have the same code".into());
        }
        for card in &cards {
            let street = match card.kind {
                CardKind::Sabotage(SabotageEffect::Street(effect))
                | CardKind::Advantage(AdvantageEffect::Street(effect)) => Some(effect),
                _ => None,
            };
            if card.copies == 0 || street.is_some_and(|effect| effect.rounds == 0) {
                return Err(format!("{} would never have any effect", card.code));
            }
        }
        Ok(Self(cards))
    }

    /// Every copy, once.
    pub fn ids(&self) -> impl Iterator<Item = CardId> + use<> {
        let copies: u32 = self.0.iter().map(|card| u32::from(card.copies)).sum();
        (0..copies).map(CardId)
    }

    #[must_use]
    pub fn get(&self, id: CardId) -> Option<&ChanceCard> {
        let mut copies = self
            .0
            .iter()
            .flat_map(|card| std::iter::repeat_n(card, card.copies.into()));
        copies.nth(usize::try_from(id.0).ok()?)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const SHIPPED: &str = include_str!("../../../data/cards/chance.json");

    #[test]
    fn every_copy_has_its_own_identifier() {
        let cards = ChanceCards::from_json(SHIPPED).unwrap();
        for card in &cards.0 {
            let same = cards.ids().filter(|&id| cards.get(id) == Some(card));
            assert_eq!(same.count(), usize::from(card.copies), "{}", card.code);
        }
        let past_the_end = u32::try_from(cards.ids().count()).unwrap();
        assert_eq!(cards.get(CardId(past_the_end)), None);
    }

    #[test]
    fn the_deck_has_every_code_the_client_translates() {
        let cards = ChanceCards::from_json(SHIPPED).unwrap();
        let codes: BTreeSet<&str> = cards.0.iter().map(|card| card.code.as_str()).collect();
        let expected = [
            "troco_da_feira",
            "conta_de_luz",
            "cpf_na_nota",
            "multa_de_transito",
            "rateio_do_churrasco",
            "vaquinha_de_aniversario",
            "trem_expresso",
            "volta_ao_inicio",
            "reforma_geral",
            "flagrante",
            "atalho",
            "contramao",
            "ta_no_papel",
            "habeas_corpus",
            "obra_parada",
            "fofoca_no_bairro",
            "greve_na_porta",
            "fiscal_na_obra",
            "propaganda",
            "passe_livre",
        ];
        assert_eq!(codes, BTreeSet::from(expected));
    }

    #[test]
    fn broken_decks_are_rejected() {
        for (from, to) in [
            ("\"copies\": 2", "\"copies\": 0"),
            ("\"rounds\": 1", "\"rounds\": 0"),
            ("\"rent\": 5000", "\"rents\": 5000"),
            ("\"type\": \"pay\"", "\"type\": \"steal\""),
            ("\"cpf_na_nota\"", "\"troco_da_feira\""),
            ("\"kind\": \"defense\"", "\"kind\": \"sabotage\""),
        ] {
            let broken = SHIPPED.replacen(from, to, 1);
            assert_ne!(broken, SHIPPED, "nothing replaced for {from}");
            assert!(ChanceCards::from_json(&broken).is_err(), "accepted {to}");
        }
    }
}
