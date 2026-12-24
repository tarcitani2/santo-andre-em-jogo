//! Whole matches without graphics or network, for invariants and future balancing.

use std::collections::BTreeSet;
use std::sync::Arc;

use sa_contracts::{Bundle, Stage, Terms};
use sa_domain::{BasisPoints, GameRng, LogicalTime, Money, PlayerId, PropertyId};

use crate::{Board, FinishReason, Game, GameCommand, GameError, GameEvent, Goals, Phase, Rules};

#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct MatchReport {
    /// Absent when the turn limit came first.
    pub winner: Option<PlayerId>,
    pub reason: Option<FinishReason>,
    pub turns: u32,
    pub deals: u32,
    pub refused_commands: u32,
}

/// Plays one match with careless bots that trade often. Checks invariants at every step.
pub fn play_match(
    board: Arc<Board>,
    rules: Arc<Rules>,
    goals: Goals,
    players: u8,
    seed: u64,
    max_turns: u32,
) -> Result<MatchReport, String> {
    let seats: Vec<PlayerId> = (0..players).map(PlayerId).collect();
    let mut game =
        Game::new(board, rules, goals, &seats, seed).map_err(|error| error.to_string())?;
    let mut bots = GameRng::from_seed(!seed);
    let mut now = LogicalTime::default();
    let mut report = MatchReport::default();

    while report.turns < max_turns && !game.is_finished() {
        now = now.plus(500);
        let mut events = game.advance(now);
        let actor = seats[bots.below(seats.len() as u64) as usize];
        let (actor, command) = match bot_trade(&game, actor, &mut bots) {
            Some(command) => (actor, Some(command)),
            None => (game.turn(), bot_turn(&game, &mut bots)),
        };
        if let Some(command) = command {
            let before = game.clone();
            match game.handle(actor, command, now) {
                Ok(more) => events.extend(more),
                Err(error) => {
                    report.refused_commands += 1;
                    check_refusal(&before, &game, error)?;
                }
            }
        }
        game.check_invariants()?;
        for event in events {
            match event {
                GameEvent::TurnStarted { .. } => report.turns += 1,
                GameEvent::DealClosed { .. } => report.deals += 1,
                GameEvent::MatchFinished { winner, reason, .. } => {
                    report.winner = Some(winner);
                    report.reason = Some(reason);
                }
                _ => {}
            }
        }
    }
    Ok(report)
}

fn check_refusal(before: &Game, after: &Game, error: GameError) -> Result<(), String> {
    if before == after {
        Ok(())
    } else {
        Err(format!("{error} changed the match state"))
    }
}

fn bot_turn(game: &Game, bots: &mut GameRng) -> Option<GameCommand> {
    match game.phase() {
        Phase::AwaitingPurchase { .. } if bots.below(4) > 0 => {
            let cash = game.balance(game.turn());
            let affordable = game.view_for(game.turn(), LogicalTime::default());
            let Phase::AwaitingPurchase { property } = game.phase() else {
                return None;
            };
            let price = affordable.properties[property.index()].quote;
            Some(if cash >= price {
                GameCommand::BuyProperty
            } else {
                GameCommand::DeclinePurchase
            })
        }
        _ => game.autopilot(bots.below(4) == 0),
    }
}

fn bot_trade(game: &Game, actor: PlayerId, bots: &mut GameRng) -> Option<GameCommand> {
    for item in game.negotiations() {
        let id = item.id();
        match item.stage() {
            Stage::Open { awaiting } if awaiting == actor => {
                let version = item.opening()?.version;
                return Some(match bots.below(4) {
                    0 => GameCommand::CloseOffer { negotiation: id },
                    1 => GameCommand::CounterOffer {
                        negotiation: id,
                        version,
                        terms: random_terms(game, actor, item.subject(), bots),
                    },
                    _ => GameCommand::AcceptOffer {
                        negotiation: id,
                        version,
                    },
                });
            }
            Stage::Window { .. } if actor != item.owner() && bots.below(6) == 0 => {
                let terms = random_terms(game, actor, item.subject(), bots);
                return Some(GameCommand::Intervene {
                    negotiation: id,
                    terms,
                });
            }
            Stage::Deciding if actor == item.owner() => {
                let offers: Vec<_> = item.offers().collect();
                let pick = offers[bots.below(offers.len() as u64) as usize];
                return Some(GameCommand::ChooseOffer {
                    negotiation: id,
                    offer: pick.id,
                    version: pick.version,
                });
            }
            _ => {}
        }
    }
    if bots.below(5) > 0 {
        return None;
    }
    let titles = game.view_for(actor, LogicalTime::default()).properties;
    let wanted = bots.below(titles.len() as u64) as usize;
    let owner = titles[wanted].owner.filter(|&owner| owner != actor)?;
    let subject = BTreeSet::from([PropertyId(wanted as u8)]);
    Some(GameCommand::PublishOffer {
        owner,
        terms: random_terms(game, actor, &subject, bots),
    })
}

fn random_terms(
    game: &Game,
    actor: PlayerId,
    subject: &BTreeSet<PropertyId>,
    bots: &mut GameRng,
) -> Terms {
    // Up to 110% of the actor's own cash, so some offers are refused on purpose.
    let share = BasisPoints(bots.below(11_000) as i32);
    let cash = game.balance(actor).scale(share).unwrap_or(Money::ZERO);
    Terms {
        gives: Bundle {
            cash,
            properties: BTreeSet::new(),
        },
        receives: Bundle {
            cash: Money::ZERO,
            properties: subject.clone(),
        },
    }
}
