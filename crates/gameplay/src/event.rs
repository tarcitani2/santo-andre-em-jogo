use sa_contracts::Terms;
use sa_domain::{
    Dice, ListingId, Money, NegotiationId, OfferId, PlayerId, PropertyId, ProposalId, RequestId,
};
use serde::{Deserialize, Serialize};

use crate::{FinishReason, OpenedGift, Standing, Weather, WorksKind};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum CloseReason {
    Refused,
    Withdrawn,
    OwnerKept,
    /// A title or the money is no longer there. Never says whose balance was short.
    ConditionsChanged,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ReleaseReason {
    Bail,
    /// Rolled a double.
    Dice,
    Card,
    /// Somebody blocked the card that had sent them there.
    Blocked,
    /// Too many failed attempts: the bail became an obligation.
    Time,
}

/// Facts the whole table may see. Never include balances or total debts here.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "event", rename_all = "snake_case")]
pub enum GameEvent {
    /// Arrived when the match was already going on.
    PlayerJoined {
        player: PlayerId,
    },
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
    /// At the company of `owner`, `player` rolled again: `amount` is the sum of the dice times
    /// `per_pip`. Whether it is really paid comes in the next events.
    FareRolled {
        player: PlayerId,
        owner: PlayerId,
        property: PropertyId,
        dice: Dice,
        per_pip: Money,
        amount: Money,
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
    /// Moved by a card, without dice.
    PlayerMoved {
        player: PlayerId,
        from: usize,
        to: usize,
    },
    /// `code` is present only for cards resolved at once. The others are secret.
    CardDrawn {
        player: PlayerId,
        code: Option<String>,
    },
    /// `amount` is the total that `player` pays or receives.
    CardEffect {
        player: PlayerId,
        code: String,
        amount: Option<Money>,
    },
    AttackOpened {
        by: PlayerId,
        code: String,
        target_property: Option<PropertyId>,
        target_player: Option<PlayerId>,
    },
    AttackBlocked {
        by: PlayerId,
    },
    AttackLanded {
        code: String,
        target_property: Option<PropertyId>,
        target_player: Option<PlayerId>,
    },
    /// The time to react is over and there was nothing left to hit.
    AttackFailed {
        by: PlayerId,
    },
    /// `neighborhood` is the only one that feels it, if there is one.
    CityEvent {
        code: String,
        neighborhood: Option<String>,
        weather: Weather,
    },
    CityEventEnded {
        code: String,
    },
    /// The Christmas train went around the board. `gifts` are spaces, `golden` among them.
    GiftTrainArrived {
        gifts: Vec<usize>,
        golden: usize,
    },
    /// Somebody passed over a present. `golden` is how it looked, whatever was inside.
    GiftOpened {
        player: PlayerId,
        space: usize,
        golden: bool,
        gift: OpenedGift,
    },
    /// The train took back what was `left` and gave `amount` to whoever had got nothing.
    GiftTrainLeft {
        left: Vec<usize>,
        consoled: Vec<PlayerId>,
        amount: Money,
    },
    /// The bank paid this rent in the place of the visitor, thanks to a present.
    RentCovered {
        player: PlayerId,
        property: PropertyId,
        amount: Money,
    },
    /// A visit that cost nothing thanks to a card or a pass.
    RentWaived {
        player: PlayerId,
        property: PropertyId,
    },
    SentToJail {
        player: PlayerId,
    },
    ReleasedFromJail {
        player: PlayerId,
        paid_by: Option<PlayerId>,
        reason: ReleaseReason,
    },
    SalePublished {
        listing: ListingId,
        owner: PlayerId,
    },
    /// By the owner, or because it can no longer happen.
    SaleWithdrawn {
        listing: ListingId,
    },
    /// What a partner received from a rent that was just paid to the owner.
    SharePaid {
        owner: PlayerId,
        partner: PlayerId,
        property: PropertyId,
        amount: Money,
    },
    /// `level` is what stands now.
    BuildingRaised {
        player: PlayerId,
        property: PropertyId,
        kind: WorksKind,
        level: u8,
    },
    /// `level` is what is left. Zero means an empty street.
    BuildingSold {
        player: PlayerId,
        property: PropertyId,
        level: u8,
    },
    /// `price` is the whole of it, before the partners take their part.
    PropertySoldToBank {
        player: PlayerId,
        property: PropertyId,
        price: Money,
    },
    PermitRequested {
        request: RequestId,
        from: PlayerId,
        property: PropertyId,
        neighbor: PropertyId,
        fee: Money,
    },
    PermitAnswered {
        request: RequestId,
        by: PlayerId,
        property: PropertyId,
        accepted: bool,
    },
    /// The request lost its conditions or is no longer needed. Never says which.
    PermitExpired {
        request: RequestId,
    },
    /// An installment paid on time. The amount is between the two sides.
    /// Installments paid before the time. How much stays between the two sides.
    LoanPaidAhead {
        player: PlayerId,
        creditor: Option<PlayerId>,
        /// Nothing is left of it.
        settled: bool,
    },
    InstallmentPaid {
        player: PlayerId,
        creditor: Option<PlayerId>,
    },
    InstallmentLate {
        player: PlayerId,
    },
    BankLoanTaken {
        player: PlayerId,
    },
    LoanProposed {
        proposal: ProposalId,
        by: PlayerId,
        lender: PlayerId,
        borrower: PlayerId,
    },
    LoanRefused {
        proposal: ProposalId,
    },
    /// A side left, the collateral is gone or the money is not there. Never says which.
    LoanExpired {
        proposal: ProposalId,
    },
    LoanSigned {
        lender: PlayerId,
        borrower: PlayerId,
    },
    /// `creditor` is absent when the bank had taken the credit over.
    Foreclosed {
        creditor: Option<PlayerId>,
        debtor: PlayerId,
        property: PropertyId,
    },
    DebtForgiven {
        creditor: PlayerId,
        debtor: PlayerId,
        amount: Money,
    },
    InstallmentsAgreed {
        creditor: PlayerId,
        debtor: PlayerId,
    },
    PlayerBankrupt {
        player: PlayerId,
    },
    /// What each creditor got from the sale of what somebody bankrupt had. No creditor means the
    /// bank. Whoever left has no secrets any more.
    EstatePaid {
        player: PlayerId,
        creditor: Option<PlayerId>,
        amount: Money,
    },
    /// The table refused to skip a debtor's turn and forced settlement or bankruptcy.
    DebtForced {
        player: PlayerId,
        creditor: Option<PlayerId>,
        amount: Money,
    },
    /// Took too long to decide and most of the others agreed to move on.
    TurnSkipped {
        player: PlayerId,
    },
    /// Voted out after a long absence.
    PlayerRemoved {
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
        terms: Box<Terms>,
    },
    /// The money offered was not there when the deal closed. The deal stands, and what was missing
    /// is now owed to the other side.
    DealOwed {
        player: PlayerId,
        creditor: PlayerId,
        amount: Money,
    },
    NegotiationClosed {
        negotiation: NegotiationId,
        reason: CloseReason,
    },
}
