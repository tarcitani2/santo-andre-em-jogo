use sa_contracts::Terms;
use sa_domain::{NegotiationId, OfferId, PlayerId};
use serde::{Deserialize, Serialize};

/// What a player may ask for during a match. Intentions only: never results.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "action", rename_all = "snake_case", deny_unknown_fields)]
pub enum GameCommand {
    RollDice,
    BuyProperty,
    DeclinePurchase,
    PayDebt,
    DeclareBankruptcy,
    EndTurn,
    PublishOffer {
        owner: PlayerId,
        terms: Terms,
    },
    CounterOffer {
        negotiation: NegotiationId,
        version: u32,
        terms: Terms,
    },
    /// Initial acceptance, which opens the intervention window.
    AcceptOffer {
        negotiation: NegotiationId,
        version: u32,
    },
    /// Refusal by the owner or withdrawal by the buyer before any acceptance.
    CloseOffer {
        negotiation: NegotiationId,
    },
    Intervene {
        negotiation: NegotiationId,
        terms: Terms,
    },
    /// Final choice by the owner after a disputed window.
    ChooseOffer {
        negotiation: NegotiationId,
        offer: OfferId,
        version: u32,
    },
    /// The owner gives up selling after a disputed window.
    KeepProperty {
        negotiation: NegotiationId,
    },
}
