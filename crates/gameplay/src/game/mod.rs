//! Match state. `handle` and `advance` are the only ways to change it.

mod city;
mod credit;
mod deck;
mod dev;
mod dues;
mod hand;
mod jail;
mod negotiation;
mod removal;
mod sales;
mod talks;
#[cfg(test)]
mod tests;
mod trade;
mod train;
mod turn;
mod valuation;
mod victory;
mod works;

use std::collections::{BTreeMap, BTreeSet, VecDeque};
use std::sync::Arc;

use sa_contracts::Negotiation;
use sa_domain::{
    CardId, Dice, GameRng, LogicalTime, Money, PlayerId, PropertyId, ProposalId, RequestId,
};
use sa_economy::{Ledger, Loan};
use serde::{Deserialize, Serialize};

use crate::{
    Content, GameCommand, GameError, GameEvent, Goals, LoanProposal, PassView, PermitRequest,
    PropertyView, PublicPlayer, RuleError, ShareView,
};

use city::ActiveEvent;
use deck::Deck;
pub use dev::TableChange;
use dues::Claim;
pub use dues::Debt;
use hand::{Attack, Mark};
use sales::Listing;
use talks::Talks;
use train::Trip;
pub use works::Building;

/// Open proposals of each kind that one player may have at the same time.
const MAX_OPEN_PROPOSALS: usize = 3;

/// Seats of the largest table.
pub const MAX_PLAYERS: usize = 8;

type Outcome = Result<(), GameError>;

/// What the match expects from the player in turn.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum Phase {
    AwaitingRoll,
    AwaitingPurchase {
        property: PropertyId,
    },
    /// At the company of somebody else. The next dice say how much the visit costs.
    AwaitingFare {
        property: PropertyId,
    },
    AwaitingPayment {
        debt: Debt,
    },
    /// One card too many in the hand.
    AwaitingDiscard,
    AwaitingEndTurn,
    Finished {
        winner: PlayerId,
    },
}

#[derive(Clone, Debug, PartialEq, Eq)]
struct Player {
    id: PlayerId,
    position: usize,
    /// Left the match, for any reason.
    is_out: bool,
    /// Left by the vote of the table and not by bankruptcy.
    was_removed: bool,
    /// Turns left in prison.
    jailed: Option<u8>,
    /// Secret, in order of arrival.
    hand: Vec<CardId>,
    /// Rents already paid by cards.
    free_rents: u8,
    /// Rents that the bank pays, thanks to a present.
    gift_rents: u8,
    /// What the bank thinks of this person, from 0 to 100. Private.
    name: u8,
    /// Round of the last loan of the bank.
    last_loan: Option<u32>,
}

impl Player {
    const fn new(id: PlayerId, name: u8) -> Self {
        Self {
            id,
            position: 0,
            is_out: false,
            was_removed: false,
            jailed: None,
            hand: Vec::new(),
            free_rents: 0,
            gift_rents: 0,
            name,
            last_loan: None,
        }
    }
}

#[derive(Clone, Debug, Default, PartialEq, Eq)]
struct Title {
    owner: Option<PlayerId>,
    building: Option<Building>,
    /// Neighbouring streets whose owners allowed works here. It lasts while none of the two
    /// streets changes hands.
    permits: BTreeSet<PropertyId>,
    marks: Vec<Mark>,
    /// Partners and their part of the rent, in basis points.
    shares: BTreeMap<PlayerId, u16>,
    /// Visits that cost nothing.
    passes: BTreeMap<PlayerId, u8>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Game {
    content: Arc<Content>,
    goals: Goals,
    rng: GameRng,
    deck: Deck<CardId>,
    attack: Option<Attack>,
    event_deck: Deck<usize>,
    /// In order of arrival.
    active_events: Vec<ActiveEvent>,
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
    listings: Vec<Listing>,
    /// Own street where the player in turn stopped in this turn. The only one that may get works.
    visiting: Option<PropertyId>,
    /// One level per turn, wherever it is.
    has_built: bool,
    permit_requests: Vec<PermitRequest>,
    loans: Vec<Loan>,
    loan_proposals: Vec<LoanProposal>,
    talks: Talks,
    /// The Christmas train, when the match has it.
    trip: Option<Trip>,
    /// One present per turn, however far the pawn goes.
    has_gift: bool,
    /// When a forced debt times out and turns into automatic bankruptcy.
    debt_deadline: Option<LogicalTime>,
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
        let unique: BTreeSet<_> = seats.iter().collect();
        if !(2..=MAX_PLAYERS).contains(&seats.len()) || unique.len() != seats.len() {
            return Err(RuleError::InvalidSetup.into());
        }
        goals.check(&content)?;
        let mut rng = GameRng::from_seed(seed);
        let copies = content
            .events
            .iter()
            .enumerate()
            .flat_map(|(index, event)| std::iter::repeat_n(index, event.copies.into()));
        Ok(Self {
            ledger: Ledger::open(seats.iter().copied(), content.rules.starting_cash)?,
            players: seats
                .iter()
                .map(|&id| Player::new(id, content.rules.credit.name.start))
                .collect(),
            titles: vec![Title::default(); content.board.properties().len()],
            deck: Deck::new(content.chance.ids(), &mut rng),
            attack: None,
            event_deck: Deck::new(copies, &mut rng),
            active_events: Vec::new(),
            trip: Trip::plan(&content, seats.len(), &mut rng),
            has_gift: false,
            debt_deadline: None,
            talks: Talks::default(),
            rng,
            round: 1,
            turn: first,
            phase: Phase::AwaitingRoll,
            next_phase: Phase::AwaitingRoll,
            claims: VecDeque::new(),
            last_dice: None,
            negotiations: Vec::new(),
            listings: Vec::new(),
            visiting: None,
            has_built: false,
            permit_requests: Vec::new(),
            loans: Vec::new(),
            loan_proposals: Vec::new(),
            next_id: 1,
            content,
            goals,
        })
    }

    /// Seats somebody in a match that is already going on, at the start of the board and with the
    /// same money that everybody had. They play after the ones who were already here.
    pub fn add_player(&mut self, player: PlayerId) -> Result<Vec<GameEvent>, GameError> {
        if self.is_finished() {
            return Err(RuleError::MatchFinished.into());
        }
        if self.active_count() >= MAX_PLAYERS || self.player(player).is_ok() {
            return Err(RuleError::InvalidSetup.into());
        }
        self.ledger
            .add_player(player, self.content.rules.starting_cash)?;
        self.players
            .push(Player::new(player, self.content.rules.credit.name.start));
        Ok(vec![GameEvent::PlayerJoined { player }])
    }

    /// Whether this seat belongs to the match, even if its player is already out.
    #[must_use]
    pub fn knows(&self, player: PlayerId) -> bool {
        self.player(player).is_ok()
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
        next.drop_broken_offers(&mut events);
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
        if self.player(actor)?.is_out {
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
            GameCommand::PublishSale { terms } => self.publish_sale(actor, terms, &mut events),
            GameCommand::AcceptSale { listing } => {
                self.accept_sale(actor, listing, now, &mut events)
            }
            GameCommand::WithdrawSale { listing } => {
                self.withdraw_sale(actor, listing, &mut events)
            }
            GameCommand::Build { property, kind } => self.build(actor, property, kind, &mut events),
            GameCommand::SellBuilding { property } => {
                self.sell_building(actor, property, &mut events)
            }
            GameCommand::SellProperty { property } => {
                self.sell_to_bank(actor, property, &mut events)
            }
            GameCommand::RequestPermit {
                property,
                neighbor,
                fee,
                pass,
            } => {
                let request = PermitRequest {
                    id: RequestId(self.new_id()),
                    from: actor,
                    property,
                    neighbor,
                    fee,
                    pass,
                };
                self.request_permit(request, &mut events)
            }
            GameCommand::AnswerPermit { request, accept } => {
                self.answer_permit(actor, request, accept, &mut events)
            }
            GameCommand::PayBail { player } => self.pay_bail(actor, player, &mut events),
            GameCommand::PlayCard {
                card,
                target_property,
                target_player,
            } => self.play_card(
                actor,
                card,
                target_property,
                target_player,
                now,
                &mut events,
            ),
            GameCommand::UseDefense { card } => self.use_defense(actor, card, now, &mut events),
            GameCommand::DiscardCard { card } => self.discard_card(actor, card, &mut events),
            GameCommand::Borrow {
                amount,
                installments,
            } => self.borrow(actor, amount, installments, &mut events),
            GameCommand::PayAhead { loan, installments } => {
                self.pay_ahead(actor, loan, installments, &mut events)
            }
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
    pub const fn debt_deadline(&self) -> Option<LogicalTime> {
        self.debt_deadline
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

    pub(crate) fn content(&self) -> &Content {
        &self.content
    }

    pub(crate) fn owner_of(&self, property: PropertyId) -> Option<PlayerId> {
        self.title(property).ok()?.owner
    }

    pub(crate) fn owned_by(&self, player: PlayerId) -> Vec<PropertyId> {
        let titles = self.property_ids().zip(&self.titles);
        let mine = titles.filter(|(_, title)| title.owner == Some(player));
        mine.map(|(id, _)| id).collect()
    }

    pub(crate) fn has_building(&self, property: PropertyId) -> bool {
        self.title(property)
            .is_ok_and(|title| title.building.is_some())
    }

    pub(crate) fn permit_requests(&self) -> &[PermitRequest] {
        &self.permit_requests
    }

    pub(crate) fn loan_proposals(&self) -> &[LoanProposal] {
        &self.loan_proposals
    }

    #[must_use]
    pub fn is_active(&self, player: PlayerId) -> bool {
        self.player(player).is_ok_and(|player| !player.is_out)
    }

    fn active_count(&self) -> usize {
        self.players.iter().filter(|player| !player.is_out).count()
    }

    pub(crate) fn public_players(&self) -> Vec<PublicPlayer> {
        self.players
            .iter()
            .map(|player| PublicPlayer {
                id: player.id,
                position: player.position,
                bankrupt: player.is_out,
                removed: player.was_removed,
                jailed: player.jailed,
                cards: u8::try_from(player.hand.len()).unwrap_or(u8::MAX),
                next_rent_free: player.free_rents > 0 || player.gift_rents > 0,
                neighborhoods: self.whole_neighborhoods(player.id),
            })
            .collect()
    }

    pub(crate) fn property_views(&self, viewer: PlayerId) -> Vec<PropertyView> {
        self.property_ids()
            .zip(&self.titles)
            .map(|(id, title)| {
                let build_options = self.build_options(viewer, id);
                let is_mine = title.owner == Some(viewer);
                let is_full = title
                    .building
                    .is_some_and(|it| it.level >= self.content.rules.works.max_level);
                PropertyView {
                    owner: title.owner,
                    quote: self.quote(id),
                    rent: self.rent(id),
                    building: title.building,
                    can_build: !build_options.is_empty(),
                    build_options,
                    sell_value: title.building.map(|_| self.level_refund(id)),
                    bank_price: (is_mine && !self.is_mortgaged(id))
                        .then(|| self.bank_price(id).unwrap_or_default()),
                    bank_proceeds: (is_mine && self.can_sell_to_bank(viewer, id))
                        .then(|| self.bank_proceeds(viewer, id).unwrap_or_default()),
                    permits: title.permits.iter().copied().collect(),
                    missing_permits: self
                        .missing_permits(viewer, id)
                        .filter(|_| is_mine && !is_full)
                        .collect(),
                    mortgaged: self.is_mortgaged(id),
                    shares: title
                        .shares
                        .iter()
                        .map(|(&player, &bps)| ShareView { player, bps })
                        .collect(),
                    passes: title
                        .passes
                        .iter()
                        .map(|(&player, &visits)| PassView { player, visits })
                        .collect(),
                    effects: title
                        .marks
                        .iter()
                        .filter_map(|it| self.effect_view(it))
                        .collect(),
                }
            })
            .collect()
    }

    /// Checks what must hold after every command. Used by tests and simulations.
    pub fn check_invariants(&self) -> Result<(), String> {
        if !self.ledger.is_balanced() {
            return Err("money was created or lost".into());
        }
        for (id, title) in self.property_ids().zip(&self.titles) {
            if title.owner.is_some_and(|owner| !self.is_active(owner)) {
                return Err("a title belongs to someone out of the match".into());
            }
            let promised: u32 = title.shares.values().map(|&bps| u32::from(bps)).sum();
            let partners = title.shares.keys().chain(title.passes.keys());
            if i64::from(promised) > i64::from(self.content.rules.max_shares.0)
                || partners.clone().any(|&id| !self.is_active(id))
                || partners.clone().any(|&id| title.owner == Some(id))
                || (title.owner.is_none() && partners.count() > 0)
            {
                return Err(format!("{id:?} has wrong partners: {title:?}"));
            }
            let levels = 1..=self.content.rules.works.max_level;
            if title.building.is_some_and(|it| {
                title.owner.is_none()
                    || !levels.contains(&it.level)
                    || self.content.board.neighborhood_of(id).is_none()
            }) {
                return Err(format!("{id:?} cannot have {:?}", title.building));
            }
        }
        self.check_loan_invariants()?;
        self.check_card_invariants()?;
        self.check_gift_invariants()?;
        for player in self.players.iter().filter(|player| player.is_out) {
            if !self.balance(player.id).is_zero() {
                return Err(format!("{:?} left and still has cash", player.id));
            }
        }
        let jail = self.content.board.jail();
        if let Some(player) = self
            .players
            .iter()
            .find(|it| it.jailed.is_some() && (it.is_out || it.position != jail))
        {
            return Err(format!("{player:?} cannot be in prison"));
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
            let offers = self.negotiations.iter().flat_map(|it| it.offers());
            let mut terms = offers
                .map(|offer| &offer.terms)
                .chain(self.listings.iter().map(|listing| &listing.terms));
            if terms.any(|terms| terms.mentions(collateral)) {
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
        if self.debt_deadline.is_some() && !matches!(self.phase, Phase::AwaitingPayment { .. }) {
            return Err("a forced debt deadline exists outside payment phase".into());
        }
        Ok(())
    }

    fn check_card_invariants(&self) -> Result<(), String> {
        let hands = self.players.iter().flat_map(|it| it.hand.iter().copied());
        let mut found: Vec<CardId> = self.deck.iter().chain(hands).collect();
        found.sort_unstable();
        if !found.into_iter().eq(self.content.chance.ids()) {
            return Err("a card is missing or is in two places".into());
        }
        let limit = usize::from(self.content.rules.hand_limit);
        for player in &self.players {
            // A debt comes before discarding, and a match may end between the two.
            let is_waiting = matches!(
                self.phase,
                Phase::AwaitingDiscard | Phase::AwaitingPayment { .. }
            );
            let may_exceed = is_waiting || self.is_finished();
            let is_discarding = may_exceed && player.id == self.turn;
            if player.hand.len() > limit + usize::from(is_discarding) {
                return Err(format!("{:?} has too many cards", player.id));
            }
            if player.is_out && !player.hand.is_empty() {
                return Err(format!("{:?} left and still has cards", player.id));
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

    pub(crate) fn property_ids(&self) -> impl Iterator<Item = PropertyId> + use<> {
        (0..).map(PropertyId).take(self.titles.len())
    }

    fn title_mut(&mut self, property: PropertyId) -> Result<&mut Title, RuleError> {
        self.titles
            .get_mut(property.index())
            .ok_or(RuleError::TitleUnavailable)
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
