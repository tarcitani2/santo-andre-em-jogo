use sa_contracts::{Stage, Terms};
use sa_domain::{
    BasisPoints, Dice, LoanId, LogicalTime, Money, NegotiationId, OfferId, PlayerId, PropertyId,
    ProposalId,
};
use sa_economy::Loan;
use serde::{Deserialize, Serialize};

use crate::{Game, Phase};

/// Everything one player is allowed to know. Only the fields that start with `my_` are private.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PlayerView {
    pub me: PlayerId,
    pub my_cash: Money,
    pub my_net_worth: Money,
    pub my_loans: Vec<LoanView>,
    pub my_credit: CreditView,
    /// What is left of the time limit, if there is one.
    pub time_left_ms: Option<u64>,
    pub round: u32,
    pub turn: PlayerId,
    pub phase: Phase,
    pub last_dice: Option<Dice>,
    pub players: Vec<PublicPlayer>,
    /// Indexed by `PropertyId`.
    pub properties: Vec<PropertyView>,
    pub negotiations: Vec<NegotiationView>,
    pub loan_proposals: Vec<LoanProposal>,
    /// Basic rate of the city, per installment.
    pub interest_bps: BasisPoints,
}

/// A loan as its two sides see it.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct LoanView {
    pub id: LoanId,
    /// Absent when the bank receives.
    pub lender: Option<PlayerId>,
    pub borrower: PlayerId,
    pub installment: Money,
    /// How many installments are left.
    pub remaining: u32,
    pub collateral: Option<PropertyId>,
}

impl From<&Loan> for LoanView {
    fn from(loan: &Loan) -> Self {
        Self {
            id: loan.id,
            lender: loan.lender,
            borrower: loan.borrower,
            installment: loan.next_installment(),
            remaining: loan.remaining(),
            collateral: loan.collateral,
        }
    }
}

/// What the bank still lends to this player.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct CreditView {
    pub limit: Money,
    /// Simple interest over the amount, for each installment.
    pub rate_bps: BasisPoints,
}

/// A loan that still needs the signature of the side that did not propose it.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct LoanProposal {
    pub id: ProposalId,
    pub by: PlayerId,
    pub lender: PlayerId,
    pub borrower: PlayerId,
    pub principal: Money,
    pub installments: u8,
    pub installment: Money,
    pub collateral: Option<PropertyId>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PublicPlayer {
    pub id: PlayerId,
    pub position: usize,
    pub bankrupt: bool,
    pub neighborhoods: u8,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PropertyView {
    pub owner: Option<PlayerId>,
    pub quote: Money,
    /// Of a street, what a visit costs now. Of a company, what each pip of the dice costs.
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
            my_net_worth: self.net_worth(me),
            my_loans: self.loans_of(me),
            my_credit: self.credit(me),
            time_left_ms: self.goals().deadline().map(|limit| now.millis_until(limit)),
            round: self.round(),
            turn: self.turn(),
            phase: self.phase(),
            last_dice: self.last_dice(),
            players: self.public_players(),
            properties: self.property_views(),
            loan_proposals: self.loan_proposals().to_vec(),
            interest_bps: self.interest(),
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
