use sa_contracts::{Stage, Terms};
use sa_domain::{Dice, LogicalTime, Money, NegotiationId, OfferId, PlayerId, PropertyId};
use serde::{Deserialize, Serialize};

use crate::{Game, Phase};

/// Everything one player is allowed to know. `my_cash` is the only balance in it.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PlayerView {
    pub me: PlayerId,
    pub my_cash: Money,
    pub turn: PlayerId,
    pub phase: Phase,
    pub last_dice: Option<Dice>,
    pub players: Vec<PublicPlayer>,
    /// Indexed by `PropertyId`.
    pub properties: Vec<PropertyView>,
    pub negotiations: Vec<NegotiationView>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PublicPlayer {
    pub id: PlayerId,
    pub position: usize,
    pub bankrupt: bool,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PropertyView {
    pub owner: Option<PlayerId>,
    pub quote: Money,
    pub rent: Money,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "stage", rename_all = "snake_case")]
pub enum StageView {
    Open { awaiting: PlayerId },
    Window { remaining_ms: u64 },
    Deciding,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct NegotiationView {
    pub id: NegotiationId,
    pub owner: PlayerId,
    pub subject: Vec<PropertyId>,
    pub stage: StageView,
    /// The first entry is the offer accepted initially.
    pub offers: Vec<OfferView>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct OfferView {
    pub id: OfferId,
    pub version: u32,
    pub buyer: PlayerId,
    pub terms: Terms,
}

impl Game {
    #[must_use]
    pub fn view_for(&self, me: PlayerId, now: LogicalTime) -> PlayerView {
        PlayerView {
            me,
            my_cash: self.balance(me),
            turn: self.turn(),
            phase: self.phase(),
            last_dice: self.last_dice(),
            players: self.public_players(),
            properties: self.property_views(),
            negotiations: self
                .negotiations()
                .iter()
                .map(|item| NegotiationView {
                    id: item.id(),
                    owner: item.owner(),
                    subject: item.subject().iter().copied().collect(),
                    stage: match item.stage() {
                        Stage::Open { awaiting } => StageView::Open { awaiting },
                        Stage::Window { closes_at } => StageView::Window {
                            remaining_ms: now.millis_until(closes_at),
                        },
                        Stage::Deciding => StageView::Deciding,
                    },
                    offers: item
                        .offers()
                        .map(|offer| OfferView {
                            id: offer.id,
                            version: offer.version,
                            buyer: offer.buyer,
                            terms: offer.terms.clone(),
                        })
                        .collect(),
                })
                .collect(),
        }
    }
}
