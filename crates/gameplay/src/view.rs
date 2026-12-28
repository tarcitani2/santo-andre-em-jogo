use sa_contracts::{Pass, Stage, Terms};
use sa_domain::{
    BasisPoints, CardId, Dice, ListingId, LoanId, LogicalTime, Money, NegotiationId, OfferId,
    PlayerId, PropertyId, ProposalId, RequestId,
};
use sa_economy::Loan;
use serde::{Deserialize, Serialize};

use crate::{Building, Game, Phase, Weather, WorksKind};

/// Everything one player is allowed to know. Only the fields that start with `my_` are private.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PlayerView {
    pub me: PlayerId,
    pub my_cash: Money,
    pub my_net_worth: Money,
    pub my_cards: Vec<CardView>,
    pub my_loans: Vec<LoanView>,
    pub my_credit: CreditView,
    /// What the viewer owes besides the loans: the obligation on the table and the ones that wait
    /// for the turn.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub my_bills: Vec<BillView>,
    /// How many proposals the viewer may still send before the turn changes hands.
    #[serde(default)]
    pub my_proposals_left: u8,
    /// What is left of the time limit, if there is one.
    pub time_left_ms: Option<u64>,
    /// Time left to settle a debt forced by the table, before automatic bankruptcy.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub debt_deadline_ms: Option<u64>,
    pub round: u32,
    pub turn: PlayerId,
    pub phase: Phase,
    pub last_dice: Option<Dice>,
    pub players: Vec<PublicPlayer>,
    /// Indexed by `PropertyId`.
    pub properties: Vec<PropertyView>,
    pub negotiations: Vec<NegotiationView>,
    pub sales: Vec<SaleView>,
    pub permit_requests: Vec<PermitRequest>,
    pub loan_proposals: Vec<LoanProposal>,
    /// Sabotage that can still be blocked.
    pub attack: Option<AttackView>,
    pub city: CityView,
    /// The presents still on the board, while the train did not come back for them.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub gift_train: Option<GiftTrainView>,
    /// Basic rate of the city, per installment.
    pub interest_bps: BasisPoints,
    /// Price of freeing one prisoner.
    pub bail: Money,
}

/// Which spaces have a present. What is inside is drawn only when somebody opens it.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct GiftTrainView {
    pub gifts: Vec<usize>,
    pub golden: Option<usize>,
    /// Counting this one.
    pub rounds_left: u32,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct CardView {
    pub id: CardId,
    pub code: String,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct ShareView {
    pub player: PlayerId,
    pub bps: u16,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PassView {
    pub player: PlayerId,
    pub visits: u8,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct EffectView {
    pub code: String,
    pub rounds_left: u8,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct AttackView {
    pub by: PlayerId,
    pub code: String,
    pub target_property: Option<PropertyId>,
    pub target_player: Option<PlayerId>,
    pub remaining_ms: u64,
}

/// The weather is scenery: the prices already include every event.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct CityView {
    pub weather: Weather,
    /// Events that will end by themselves.
    pub events: Vec<CityEventView>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct CityEventView {
    pub code: String,
    /// Identifier of the only neighbourhood that feels it, if there is one.
    pub neighborhood: Option<String>,
    pub rounds_left: u8,
}

/// One more level, with the numbers to confirm before building.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct BuildOption {
    pub kind: WorksKind,
    pub level: u8,
    pub cost: Money,
    /// What the street would charge with this level.
    pub rent: Money,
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
    /// All that is still owed.
    pub balance: Money,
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
            balance: loan.balance,
            collateral: loan.collateral,
        }
    }
}

/// Something to pay at once, or as soon as the turn comes.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct BillView {
    /// Absent when the bank receives.
    pub creditor: Option<PlayerId>,
    pub amount: Money,
    /// The property visited, when this is its rent.
    pub property: Option<PropertyId>,
}

/// What the bank still lends to this player.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct CreditView {
    /// How much may be taken now. Zero while there is a `refusal`.
    pub limit: Money,
    /// Simple interest over the amount, for each installment.
    pub rate_bps: BasisPoints,
    /// Longest term of any loan, of the bank or between players.
    pub max_installments: u8,
    /// What the bank thinks of this person, from 0 to 100.
    pub name: u8,
    /// Code of the tier of that name, in the rules.
    pub tier: String,
    /// The name that reaches the next tier, if there is a better one.
    pub next_name: Option<u8>,
    /// What the bank would give for the properties that are not collateral.
    pub power: Money,
    /// The most that this person may owe in all. `owed` is already part of it.
    pub ceiling: Money,
    pub owed: Money,
    pub open_loans: u8,
    pub most_loans: u8,
    /// When the bank listens again, if it is still too soon.
    pub next_round: Option<u32>,
    /// Why the bank does not lend now, whatever the amount.
    pub refusal: Option<String>,
    /// Ready examples. The bank accepts any amount up to the limit.
    pub offers: Vec<CreditOffer>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct CreditOffer {
    pub amount: Money,
    pub installments: u8,
    pub installment: Money,
}

/// A request to build that waits for the owner of `neighbor`.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PermitRequest {
    pub id: RequestId,
    pub from: PlayerId,
    pub property: PropertyId,
    pub neighbor: PropertyId,
    pub fee: Money,
    /// Visits without rent, on top of the fee.
    pub pass: Option<Pass>,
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
    /// Left the match, by bankruptcy or by vote.
    pub bankrupt: bool,
    /// Left by vote. Always false for who went bankrupt.
    pub removed: bool,
    /// Attempts to leave prison before the bail is charged.
    pub jailed: Option<u8>,
    /// How many cards, never which.
    pub cards: u8,
    /// Played a card that pays for the next rent.
    pub next_rent_free: bool,
    pub neighborhoods: u8,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PropertyView {
    pub owner: Option<PlayerId>,
    pub quote: Money,
    /// Of a street, what a visit costs now. Of a company, what each pip of the dice costs.
    pub rent: Money,
    pub building: Option<Building>,
    /// Whether the viewer could add a level here, apart from the cost and the moment.
    pub can_build: bool,
    /// The levels the viewer could add. Empty when `can_build` is false.
    pub build_options: Vec<BuildOption>,
    /// What the bank pays back for one level of the building.
    pub sell_value: Option<Money>,
    /// What the bank pays the viewer for the whole property. Absent when it is not theirs, or is
    /// the collateral of a loan.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub bank_price: Option<Money>,
    /// What the viewer keeps after partners' shares when selling to the bank. Absent when it
    /// cannot be sold to the bank right now.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub bank_proceeds: Option<Money>,
    /// Neighbouring streets that already allowed works here.
    pub permits: Vec<PropertyId>,
    /// Neighbouring streets that still have to allow the viewer, who owns this one.
    pub missing_permits: Vec<PropertyId>,
    /// Collateral of a loan.
    pub mortgaged: bool,
    /// Partners in the rent.
    pub shares: Vec<ShareView>,
    /// Who still has free visits.
    pub passes: Vec<PassView>,
    /// Cards that still act on this street.
    pub effects: Vec<EffectView>,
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
    /// Whoever made the current terms still cannot take them back.
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub firm: bool,
    /// The first entry is the offer accepted initially.
    pub offers: Vec<OfferView>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct OfferView {
    pub id: OfferId,
    pub version: u32,
    pub buyer: PlayerId,
    pub terms: Terms,
    pub shown: ShownItems,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct SaleView {
    pub id: ListingId,
    pub owner: PlayerId,
    pub terms: Terms,
    pub shown: ShownItems,
}

/// The secret items that their holders put on the table with these terms. Nobody could
/// judge the offer without knowing them.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct ShownItems {
    pub cards: Vec<CardView>,
    pub loans: Vec<LoanView>,
}

impl Game {
    #[must_use]
    pub fn view_for(&self, me: PlayerId, now: LogicalTime) -> PlayerView {
        PlayerView {
            me,
            my_cash: self.balance(me),
            my_net_worth: self.net_worth(me),
            my_cards: self.cards_of(me),
            my_loans: self.loans_of(me),
            my_credit: self.credit(me),
            my_bills: self.bills_of(me),
            my_proposals_left: self.proposals_left(me),
            time_left_ms: self.goals().deadline().map(|limit| now.millis_until(limit)),
            debt_deadline_ms: self.debt_deadline().map(|at| now.millis_until(at)),
            round: self.round(),
            turn: self.turn(),
            phase: self.phase(),
            last_dice: self.last_dice(),
            players: self.public_players(),
            properties: self.property_views(me),
            sales: self.sale_views(),
            permit_requests: self.permit_requests().to_vec(),
            loan_proposals: self.loan_proposals().to_vec(),
            attack: self.attack_view(now),
            city: self.city_view(),
            gift_train: self.gift_train_view(),
            interest_bps: self.interest(),
            bail: self.bail(),
            negotiations: self
                .negotiations()
                .iter()
                .map(|item| NegotiationView {
                    id: item.id(),
                    owner: item.owner(),
                    subject: item.subject().properties.iter().copied().collect(),
                    stage: match item.stage() {
                        Stage::Open { awaiting } => StageView::Open { awaiting },
                        Stage::Window { closes_at } => StageView::Window {
                            remaining_ms: now.millis_until(closes_at),
                        },
                        Stage::Deciding => StageView::Deciding,
                    },
                    firm: self.is_firm_deal(item.id()),
                    offers: item
                        .offers()
                        .map(|offer| OfferView {
                            id: offer.id,
                            version: offer.version,
                            buyer: offer.buyer,
                            terms: offer.terms.clone(),
                            shown: self.shown_items(&offer.terms),
                        })
                        .collect(),
                })
                .collect(),
        }
    }
}
