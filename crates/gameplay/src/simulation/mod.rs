//! Whole matches without graphics or network, for invariants and balancing.

mod bots;

pub use bots::{Mind, bot_answer, bot_offer, bot_turn};

use std::sync::Arc;

use sa_domain::{GameRng, LogicalTime, Money, PlayerId};

use crate::{Content, Debt, FinishReason, Game, GameCommand, GameError, GameEvent, Goals, Phase};

#[derive(Clone, Copy, Debug)]
pub struct Setup {
    pub goals: Goals,
    pub players: u8,
    pub seed: u64,
    pub max_turns: u32,
    /// What the players keep in the pocket. Zero makes them impulsive.
    pub reserve: Money,
    /// Sometimes somebody disappears and is voted out.
    pub removals: bool,
}

/// What happened in a match. The counters tell whether the bots really used each rule.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct MatchReport {
    /// Absent when the turn limit came first.
    pub winner: Option<PlayerId>,
    pub reason: Option<FinishReason>,
    pub turns: u32,
    pub deals: u32,
    pub works: u32,
    pub bank_sales: u32,
    pub permits: u32,
    pub bank_loans: u32,
    pub private_loans: u32,
    pub renegotiations: u32,
    pub paid_ahead: u32,
    pub foreclosures: u32,
    pub sabotages: u32,
    pub defenses: u32,
    pub city_events: u32,
    pub arrests: u32,
    pub shares_paid: u32,
    pub waived_rents: u32,
    pub gifts: u32,
    pub covered_rents: u32,
    pub removals: u32,
    pub refused_commands: u32,
    pub ruined_by: Ruin,
    /// When somebody had to leave for the first time.
    pub first_ruin: Option<u32>,
}

/// What people could not pay when they gave up.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Ruin {
    pub rent: u32,
    pub bank_loan: u32,
    pub private_loan: u32,
    pub other: u32,
}

/// Plays one match with bots that try everything. Checks invariants at every step.
pub fn play_match(content: Arc<Content>, setup: Setup) -> Result<MatchReport, String> {
    let seats: Vec<PlayerId> = (0..setup.players).map(PlayerId).collect();
    let mut game =
        Game::new(content, setup.goals, &seats, setup.seed).map_err(|error| error.to_string())?;
    let mut rng = GameRng::from_seed(!setup.seed);
    let mut now = LogicalTime::default();
    let mut report = MatchReport::default();
    let mut mind = Mind {
        reserve: setup.reserve,
        stuck: 0,
    };

    while report.turns < setup.max_turns && !game.is_finished() {
        now = now.plus(if game.window_is_open() { 2_000 } else { 500 });
        let mut events = game.advance(now);
        mind.stuck = match game.phase() {
            Phase::AwaitingPayment { .. } => mind.stuck + 1,
            _ => 0,
        };
        let guest = seats[bots::pick(&mut rng, seats.len())];
        if setup.removals && rng.below(800) == 0 && game.is_active(guest) {
            events.extend(game.remove_player(guest).map_err(|it| it.to_string())?);
        }
        let choice = bot_answer(&game, guest, mind, &mut rng)
            .or_else(|| {
                let speaks = rng.below(10) == 0;
                speaks.then(|| bot_offer(&game, guest, mind, &mut rng))?
            })
            .map(|command| (guest, command))
            .or_else(|| Some((game.turn(), bot_turn(&game, mind, &mut rng)?)));
        if let Some((actor, command)) = choice {
            events.extend(try_command(&mut game, actor, command, now, &mut report)?);
        }
        game.check_invariants()?;
        for event in &events {
            report.count(event);
        }
    }
    Ok(report)
}

fn try_command(
    game: &mut Game,
    actor: PlayerId,
    command: GameCommand,
    now: LogicalTime,
    report: &mut MatchReport,
) -> Result<Vec<GameEvent>, String> {
    let before = game.clone();
    match game.handle(actor, command.clone(), now) {
        Ok(events) => {
            if let (GameCommand::DeclareBankruptcy, Phase::AwaitingPayment { debt }) =
                (&command, before.phase())
            {
                report.ruined_by.count(debt);
                report.first_ruin.get_or_insert(report.turns);
            }
            Ok(events)
        }
        Err(error) => {
            report.refused_commands += 1;
            check_refusal(&before, game, error)?;
            Ok(Vec::new())
        }
    }
}

fn check_refusal(before: &Game, after: &Game, error: GameError) -> Result<(), String> {
    if before == after {
        Ok(())
    } else {
        Err(format!("{error} changed the match state"))
    }
}

impl Ruin {
    fn count(&mut self, debt: Debt) {
        let counter = match (debt.loan, debt.property, debt.creditor) {
            (Some(_), _, None) => &mut self.bank_loan,
            (Some(_), _, Some(_)) => &mut self.private_loan,
            (None, Some(_), _) => &mut self.rent,
            _ => &mut self.other,
        };
        *counter += 1;
    }
}

impl MatchReport {
    fn count(&mut self, event: &GameEvent) {
        let counter = match event {
            GameEvent::MatchFinished { winner, reason, .. } => {
                self.winner = Some(*winner);
                self.reason = Some(*reason);
                return;
            }
            GameEvent::TurnStarted { .. } => &mut self.turns,
            GameEvent::DealClosed { .. } => &mut self.deals,
            GameEvent::BuildingRaised { .. } => &mut self.works,
            GameEvent::PropertySoldToBank { .. } => &mut self.bank_sales,
            GameEvent::PermitAnswered { accepted: true, .. } => &mut self.permits,
            GameEvent::BankLoanTaken { .. } => &mut self.bank_loans,
            GameEvent::LoanSigned { .. } => &mut self.private_loans,
            GameEvent::InstallmentsAgreed { .. } | GameEvent::DebtForgiven { .. } => {
                &mut self.renegotiations
            }
            GameEvent::LoanPaidAhead { .. } => &mut self.paid_ahead,
            GameEvent::Foreclosed { .. } => &mut self.foreclosures,
            GameEvent::AttackLanded { .. } => &mut self.sabotages,
            GameEvent::AttackBlocked { .. } => &mut self.defenses,
            GameEvent::CityEvent { .. } => &mut self.city_events,
            GameEvent::SentToJail { .. } => &mut self.arrests,
            GameEvent::SharePaid { .. } => &mut self.shares_paid,
            GameEvent::RentWaived { .. } => &mut self.waived_rents,
            GameEvent::GiftOpened { .. } => &mut self.gifts,
            GameEvent::RentCovered { .. } => &mut self.covered_rents,
            GameEvent::PlayerRemoved { .. } => &mut self.removals,
            _ => return,
        };
        *counter += 1;
    }
}
