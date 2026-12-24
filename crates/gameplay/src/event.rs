use sa_contracts::Terms;
use sa_domain::{Dice, Money, NegotiationId, OfferId, PlayerId, PropertyId};
use serde::{Deserialize, Serialize};

use crate::{FinishReason, Standing};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum CloseReason {
    Refused,
    Withdrawn,
    OwnerKept,
    /// A title or the money is no longer there. Never says whose balance was short.
    ConditionsChanged,
}

/// Facts the whole table may see. Never include balances or total debts here.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "event", rename_all = "snake_case")]
pub enum GameEvent {
    RoundStarted {
        round: u32,
    },
    TurnStarted {
        player: PlayerId,
    },
    DiceRolled {
        player: PlayerId,
        dice: Dice,
        from: usize,
        to: usize,
    },
    SalaryPaid {
        player: PlayerId,
        amount: Money,
    },
    RefundPaid {
        player: PlayerId,
        amount: Money,
    },
    PropertyBought {
        player: PlayerId,
        property: PropertyId,
        price: Money,
    },
    PurchaseDeclined {
        player: PlayerId,
        property: PropertyId,
    },
    /// `creditor` is absent when the bank receives.
    ObligationPaid {
        player: PlayerId,
        creditor: Option<PlayerId>,
        amount: Money,
    },
    ObligationPending {
        player: PlayerId,
        creditor: Option<PlayerId>,
        amount: Money,
    },
    PlayerBankrupt {
        player: PlayerId,
    },
    /// The only event that reveals how much everyone is worth.
    MatchFinished {
        winner: PlayerId,
        reason: FinishReason,
        standings: Vec<Standing>,
    },
    OfferPublished {
        negotiation: NegotiationId,
        buyer: PlayerId,
        owner: PlayerId,
    },
    OfferCountered {
        negotiation: NegotiationId,
        by: PlayerId,
        version: u32,
    },
    WindowOpened {
        negotiation: NegotiationId,
        by: PlayerId,
    },
    RivalOffer {
        negotiation: NegotiationId,
        offer: OfferId,
        buyer: PlayerId,
    },
    /// One offer lost its conditions and left the dispute. The others remain.
    OfferExpired {
        negotiation: NegotiationId,
        offer: OfferId,
        buyer: PlayerId,
    },
    DecisionPending {
        negotiation: NegotiationId,
        owner: PlayerId,
    },
    DealClosed {
        negotiation: NegotiationId,
        owner: PlayerId,
        buyer: PlayerId,
        terms: Terms,
    },
    NegotiationClosed {
        negotiation: NegotiationId,
        reason: CloseReason,
    },
}
