//! Match state. `handle` and `advance` are the only ways to change it.

mod credit;
mod dues;
mod negotiation;
#[cfg(test)]
mod tests;
mod turn;
mod valuation;
mod victory;

use std::collections::VecDeque;
use std::sync::Arc;

use sa_contracts::Negotiation;
use sa_domain::{Dice, GameRng, LogicalTime, Money, PlayerId, PropertyId, ProposalId};
use sa_economy::{Ledger, Loan};
use serde::{Deserialize, Serialize};

use crate::{
    Content, GameCommand, GameError, GameEvent, Goals, LoanProposal, PropertyView, PublicPlayer,
    RuleError,
};

use dues::Claim;
pub use dues::Debt;

/// Open proposals of each kind that one player may have at the same time.
const MAX_OPEN_PROPOSALS: usize = 3;

type Outcome = Result<(), GameError>;

/// What the match expects from the player in turn.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum Phase {
    AwaitingRoll,
    AwaitingPurchase { property: PropertyId },
    AwaitingPayment { debt: Debt },
    AwaitingEndTurn,
    Finished { winner: PlayerId },
}

#[derive(Clone, Debug, PartialEq, Eq)]
struct Player {
    id: PlayerId,
    position: usize,
    bankrupt: bool,
    /// Installments not paid on time. The bank charges more because of them.
    late_installments: u32,
}

#[derive(Clone, Debug, PartialEq, Eq)]
struct Title {
    owner: Option<PlayerId>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Game {
    content: Arc<Content>,
    goals: Goals,
    rng: GameRng,
    ledger: Ledger,
    players: Vec<Player>,
    titles: Vec<Title>,
    /// Grows each time the turn comes back around to the first seats.
    round: u32,
    turn: PlayerId,
    phase: Phase,
    /// Where the turn goes after the pending obligations.
    next_phase: Phase,
    claims: VecDeque<Claim>,
    last_dice: Option<Dice>,
    negotiations: Vec<Negotiation>,
    loans: Vec<Loan>,
    loan_proposals: Vec<LoanProposal>,
    /// Shared by everything that needs an identifier.
    next_id: u32,
}

impl Game {
    /// Starts a match. Seats play in the given order.
    pub fn new(
        content: Arc<Content>,
        goals: Goals,
        seats: &[PlayerId],
        seed: u64,
    ) -> Result<Self, GameError> {
        let first = *seats.first().ok_or(RuleError::InvalidSetup)?;
        let unique: std::collections::BTreeSet<_> = seats.iter().collect();
        if !(2..=6).contains(&seats.len()) || unique.len() != seats.len() {
            return Err(RuleError::InvalidSetup.into());
        }
        goals.check(&content)?;
        Ok(Self {
            ledger: Ledger::open(seats.iter().copied(), content.rules.starting_cash)?,
            players: seats
                .iter()
                .map(|&id| Player {
                    id,
                    position: 0,
                    bankrupt: false,
                    late_installments: 0,
                })
                .collect(),
            titles: vec![Title { owner: None }; content.board.properties().len()],
            rng: GameRng::from_seed(seed),
            round: 1,
            turn: first,
            phase: Phase::AwaitingRoll,
            next_phase: Phase::AwaitingRoll,
            claims: VecDeque::new(),
            last_dice: None,
            negotiations: Vec::new(),
            loans: Vec::new(),
            loan_proposals: Vec::new(),
            next_id: 1,
            content,
            goals,
        })
    }

    /// Runs one command entirely or not at all.
    ///
    /// Call [`Game::advance`] with the same `now` first, so expired windows are resolved
    /// before the command is judged.
    pub fn handle(
        &mut self,
        actor: PlayerId,
        command: GameCommand,
        now: LogicalTime,
    ) -> Result<Vec<GameEvent>, GameError> {
        // The state is a few hundred bytes. Working on a copy makes every command atomic.
        let mut next = self.clone();
        let mut events = next.execute(actor, command, now)?;
        next.settle_goals(&mut events);
        *self = next;
        Ok(events)
    }

    fn execute(
        &mut self,
        actor: PlayerId,
        command: GameCommand,
        now: LogicalTime,
    ) -> Result<Vec<GameEvent>, GameError> {
        if self.is_finished() {
            return Err(RuleError::MatchFinished.into());
        }
        if self.player(actor)?.bankrupt {
            return Err(RuleError::OutOfMatch.into());
        }
        let mut events = Vec::new();
        match command {
            GameCommand::RollDice => self.roll_dice(actor, &mut events),
            GameCommand::BuyProperty => self.buy_property(actor, &mut events),
            GameCommand::DeclinePurchase => self.decline_purchase(actor, &mut events),
            GameCommand::PayDebt => self.pay_debt(actor, &mut events),
            GameCommand::DeclareBankruptcy => self.declare_bankruptcy(actor, &mut events),
            GameCommand::EndTurn => self.end_turn(actor, &mut events),
            GameCommand::PublishOffer { owner, terms } => {
                self.publish_offer(actor, owner, terms, &mut events)
            }
            GameCommand::CounterOffer {
                negotiation,
                version,
                terms,
            } => self.counter_offer(actor, negotiation, version, terms, &mut events),
            GameCommand::AcceptOffer {
                negotiation,
                version,
            } => self.accept_offer(actor, negotiation, version, now, &mut events),
            GameCommand::CloseOffer { negotiation } => {
                self.close_offer(actor, negotiation, &mut events)
            }
            GameCommand::Intervene { negotiation, terms } => {
                self.intervene(actor, negotiation, terms, now, &mut events)
            }
            GameCommand::ChooseOffer {
                negotiation,
                offer,
                version,
            } => self.choose_offer(actor, negotiation, offer, version, &mut events),
            GameCommand::KeepProperty { negotiation } => {
                self.keep_property(actor, negotiation, &mut events)
            }
            GameCommand::Borrow {
                amount,
                installments,
            } => self.borrow(actor, amount, installments, &mut events),
            GameCommand::ProposeLoan {
                lender,
                borrower,
                principal,
                installments,
                installment,
                collateral,
            } => {
                let terms = LoanProposal {
                    id: ProposalId(self.new_id()),
                    by: actor,
                    lender,
                    borrower,
                    principal,
                    installments,
                    installment,
                    collateral,
                };
                self.propose_loan(terms, &mut events)
            }
            GameCommand::AnswerLoan { proposal, accept } => {
                self.answer_loan(actor, proposal, accept, &mut events)
            }
            GameCommand::WithdrawLoan { proposal } => {
                self.withdraw_loan(actor, proposal, &mut events)
            }
            GameCommand::Foreclose => self.foreclose(actor, &mut events),
            GameCommand::ForgiveDebt { amount } => self.forgive_debt(actor, amount, &mut events),
            GameCommand::ProposeInstallments { installments } => {
                self.propose_installments(actor, installments)
            }
            GameCommand::AnswerInstallments { accept } => {
                self.answer_installments(actor, accept, &mut events)
            }
        }?;
        Ok(events)
    }

    #[must_use]
    pub const fn goals(&self) -> Goals {
        self.goals
    }

    #[must_use]
    pub const fn round(&self) -> u32 {
        self.round
    }

    #[must_use]
    pub const fn turn(&self) -> PlayerId {
        self.turn
    }

    #[must_use]
    pub const fn phase(&self) -> Phase {
        self.phase
    }

    #[must_use]
    pub const fn is_finished(&self) -> bool {
        matches!(self.phase, Phase::Finished { .. })
    }

    #[must_use]
    pub const fn last_dice(&self) -> Option<Dice> {
        self.last_dice
    }

    /// Private information: send it only to its owner.
    #[must_use]
    pub fn balance(&self, player: PlayerId) -> Money {
        self.ledger.balance(player)
    }

    #[must_use]
    pub fn negotiations(&self) -> &[Negotiation] {
        &self.negotiations
    }

    pub(crate) fn loan_proposals(&self) -> &[LoanProposal] {
        &self.loan_proposals
    }

    #[must_use]
    pub fn is_active(&self, player: PlayerId) -> bool {
        self.player(player).is_ok_and(|player| !player.bankrupt)
    }

    pub(crate) fn public_players(&self) -> Vec<PublicPlayer> {
        self.players
            .iter()
            .map(|player| PublicPlayer {
                id: player.id,
                position: player.position,
                bankrupt: player.bankrupt,
                neighborhoods: self.whole_neighborhoods(player.id),
            })
            .collect()
    }

    pub(crate) fn property_views(&self) -> Vec<PropertyView> {
        self.property_ids()
            .zip(&self.titles)
            .map(|(id, title)| PropertyView {
                owner: title.owner,
                quote: self.quote(id),
                rent: self.rent(id),
            })
            .collect()
    }

    /// Checks what must hold after every command. Used by tests and simulations.
    pub fn check_invariants(&self) -> Result<(), String> {
        if !self.ledger.is_balanced() {
            return Err("money was created or lost".into());
        }
        for title in &self.titles {
            if title.owner.is_some_and(|owner| !self.is_active(owner)) {
                return Err("a title belongs to someone out of the match".into());
            }
        }
        self.check_loan_invariants()?;
        for player in self.players.iter().filter(|player| player.bankrupt) {
            if !self.balance(player.id).is_zero() {
                return Err(format!("{:?} is bankrupt and still has cash", player.id));
            }
        }
        if !self.is_finished() && !self.is_active(self.turn) {
            return Err("the turn belongs to someone out of the match".into());
        }
        if self
            .negotiations
            .iter()
            .filter(|item| is_in_window(item))
            .count()
            > 1
        {
            return Err("more than one window is open".into());
        }
        Ok(())
    }

    fn check_loan_invariants(&self) -> Result<(), String> {
        for loan in &self.loans {
            let sides = [Some(loan.borrower), loan.lender];
            if sides.into_iter().flatten().any(|id| !self.is_active(id)) {
                return Err(format!("{loan:?} has a side out of the match"));
            }
            if loan.lender == Some(loan.borrower) || loan.balance.is_zero() {
                return Err(format!("{loan:?} should be over"));
            }
            let Some(collateral) = loan.collateral else {
                continue;
            };
            if self.title(collateral).map(|title| title.owner) != Ok(Some(loan.borrower)) {
                return Err(format!("{loan:?} is secured by someone else's property"));
            }
            let same = |item: &&Loan| item.collateral == loan.collateral;
            if self.loans.iter().filter(same).count() > 1 {
                return Err(format!("{collateral:?} secures two loans"));
            }
            let is_offered = |offer: &sa_contracts::Offer| {
                let terms = &offer.terms;
                [&terms.gives, &terms.receives]
                    .iter()
                    .any(|side| side.properties.contains(&collateral))
            };
            if self
                .negotiations
                .iter()
                .flat_map(|it| it.offers())
                .any(is_offered)
            {
                return Err(format!(
                    "{collateral:?} is collateral and is being negotiated"
                ));
            }
        }
        for claim in &self.claims {
            if !self.is_active(claim.debtor) {
                return Err(format!("{claim:?} is owed by someone out of the match"));
            }
        }
        Ok(())
    }

    const fn new_id(&mut self) -> u32 {
        let id = self.next_id;
        self.next_id += 1;
        id
    }

    fn player(&self, id: PlayerId) -> Result<&Player, RuleError> {
        self.players
            .iter()
            .find(|player| player.id == id)
            .ok_or(RuleError::NotInMatch)
    }

    fn player_mut(&mut self, id: PlayerId) -> Result<&mut Player, RuleError> {
        self.players
            .iter_mut()
            .find(|player| player.id == id)
            .ok_or(RuleError::NotInMatch)
    }

    fn property_ids(&self) -> impl Iterator<Item = PropertyId> + use<> {
        (0..).map(PropertyId).take(self.titles.len())
    }

    fn title(&self, property: PropertyId) -> Result<&Title, RuleError> {
        self.titles
            .get(property.index())
            .ok_or(RuleError::TitleUnavailable)
    }
}

const fn is_in_window(negotiation: &Negotiation) -> bool {
    matches!(negotiation.stage(), sa_contracts::Stage::Window { .. })
}
