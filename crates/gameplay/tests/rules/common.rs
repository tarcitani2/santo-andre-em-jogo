use std::collections::BTreeSet;
use std::sync::Arc;

use sa_contracts::{Bundle, Terms};
use sa_domain::{LogicalTime, Money, PlayerId, PropertyId};
use sa_gameplay::{Content, Game, GameCommand, Goals, Phase};

pub const T0: LogicalTime = LogicalTime(0);

/// The shipped data. Tests read prices from it and never assume them.
pub fn content() -> Arc<Content> {
    Arc::new(Content::embedded().unwrap())
}

pub fn new_game(players: u8, seed: u64) -> Game {
    new_game_with(Goals::default(), players, seed)
}

pub fn new_game_with(goals: Goals, players: u8, seed: u64) -> Game {
    let seats: Vec<PlayerId> = (0..players).map(PlayerId).collect();
    Game::new(content(), goals, &seats, seed).unwrap()
}

pub fn money(reais: i64) -> Money {
    Money::from_cents(reais * 100).unwrap()
}

pub fn owner_of(game: &Game, property: PropertyId) -> Option<PlayerId> {
    game.view_for(PlayerId(0), T0).properties[property.index()].owner
}

pub fn owned_by(game: &Game, player: PlayerId) -> Vec<PropertyId> {
    let owners = game.view_for(player, T0).properties;
    (0..owners.len() as u8)
        .map(PropertyId)
        .filter(|id| owners[id.index()].owner == Some(player))
        .collect()
}

/// Everyone buys what they can until `done` holds.
pub fn play_until(game: &mut Game, done: impl Fn(&Game) -> bool) {
    assert!(
        try_play_until(game, done),
        "the condition was never reached"
    );
}

pub fn try_play_until(game: &mut Game, mut done: impl FnMut(&Game) -> bool) -> bool {
    for _ in 0..2_000 {
        if done(game) {
            return true;
        }
        if game.is_finished() {
            return false;
        }
        let actor = game.turn();
        let command = match game.phase() {
            Phase::AwaitingPurchase { property }
                if game.balance(actor)
                    >= game.view_for(actor, T0).properties[property.index()].quote =>
            {
                GameCommand::BuyProperty
            }
            _ => game
                .autopilot(true)
                .expect("the match should be able to go on"),
        };
        game.handle(actor, command, T0).unwrap();
    }
    false
}

pub fn cash_offer(reais: i64, property: PropertyId) -> Terms {
    Terms {
        gives: Bundle {
            cash: money(reais),
            properties: BTreeSet::new(),
        },
        receives: Bundle {
            cash: Money::ZERO,
            properties: BTreeSet::from([property]),
        },
    }
}
