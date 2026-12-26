use sa_contracts::{Pass, Terms};
use sa_domain::{
    CardId, ListingId, LoanId, Money, NegotiationId, OfferId, PlayerId, PropertyId, ProposalId,
    RequestId,
};
use serde::{Deserialize, Serialize};

use crate::WorksKind;

/// What a player may ask for during a match. Intentions only: never results.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "action", rename_all = "snake_case", deny_unknown_fields)]
pub enum GameCommand {
    RollDice,
    BuyProperty,
    DeclinePurchase,
    PayDebt,
    /// Gives up on a debt that the cash does not cover. Collateral goes first, if there is any.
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
    /// The owner announces a sale to everybody. `terms` are those of whoever accepts.
    PublishSale {
        terms: Terms,
    },
    /// The first to accept opens the intervention window.
    AcceptSale {
        listing: ListingId,
    },
    WithdrawSale {
        listing: ListingId,
    },
    /// Adds one level. The kind is chosen at the first level.
    Build {
        property: PropertyId,
        kind: WorksKind,
    },
    /// Returns one level to the bank.
    SellBuilding {
        property: PropertyId,
    },
    /// Hands a street or company to the bank for less than it is worth.
    SellProperty {
        property: PropertyId,
    },
    /// Asks the owner of `neighbor` to allow works on `property`. The fee may be zero, and
    /// `pass` offers visits without rent to a property of the sender.
    RequestPermit {
        property: PropertyId,
        neighbor: PropertyId,
        fee: Money,
        #[serde(default)]
        pass: Option<Pass>,
    },
    AnswerPermit {
        request: RequestId,
        accept: bool,
    },
    /// Frees `player` from prison at the expense of the sender.
    PayBail {
        player: PlayerId,
    },
    /// Uses a card of one's own hand, with the target that the card asks for.
    PlayCard {
        card: CardId,
        target_property: Option<PropertyId>,
        target_player: Option<PlayerId>,
    },
    /// Blocks the sabotage on the table.
    UseDefense {
        card: CardId,
    },
    DiscardCard {
        card: CardId,
    },
    /// Takes money from the bank, to pay one installment at the start of each turn.
    Borrow {
        amount: Money,
        installments: u8,
    },
    /// Pays the next installments of a loan before they are due.
    PayAhead {
        loan: LoanId,
        installments: u8,
    },
    /// Sent by either side. Only the other one can sign it.
    ProposeLoan {
        lender: PlayerId,
        borrower: PlayerId,
        principal: Money,
        installments: u8,
        installment: Money,
        /// A property of the borrower.
        collateral: Option<PropertyId>,
    },
    AnswerLoan {
        proposal: ProposalId,
        accept: bool,
    },
    WithdrawLoan {
        proposal: ProposalId,
    },
    /// The creditor of an overdue secured installment takes the collateral and settles the loan.
    Foreclose,
    /// The creditor of the pending obligation reduces it. The whole amount forgives it.
    ForgiveDebt {
        amount: Money,
    },
    /// The debtor asks to pay the pending obligation later, without interest.
    ProposeInstallments {
        installments: u8,
    },
    AnswerInstallments {
        accept: bool,
    },
}
