//! Goals chosen by the host. The first condition met ends the match.

use crate::common::*;
use sa_domain::{LogicalTime, NegotiationId, PlayerId, PropertyId};
use sa_gameplay::{
    FinishReason, Game, GameCommand, GameError, GameEvent, Goals, Phase, RuleError, Standing,
};

const MINUTE: u64 = 60_000;
const LIMIT: LogicalTime = LogicalTime(5 * MINUTE);

fn time_limit() -> Goals {
    Goals {
        time_limit_ms: Some(LIMIT.0),
        ..Goals::default()
    }
}

fn result(events: &[GameEvent]) -> (PlayerId, FinishReason, &[Standing]) {
    let found = events.iter().find_map(|event| match event {
        GameEvent::MatchFinished {
            winner,
            reason,
            standings,
        } => Some((*winner, *reason, standings.as_slice())),
        _ => None,
    });
    found.expect("the match should have finished")
}

/// Someone owns a street and somebody else has an accepted offer for it, since `at`.
fn match_with_window(at: LogicalTime) -> (Game, PlayerId, PlayerId, PropertyId) {
    let mut game = new_game_with(time_limit(), 3, 11);
    let owned = |game: &Game| (0..3).any(|id| !owned_by(game, PlayerId(id)).is_empty());
    play_until(&mut game, owned);
    let owner = (0..3)
        .map(PlayerId)
        .find(|&id| !owned_by(&game, id).is_empty())
        .unwrap();
    let street = owned_by(&game, owner)[0];
    let buyer = PlayerId((owner.0 + 1) % 3);
    let terms = cash_offer(100_000, street);
    game.handle(buyer, GameCommand::PublishOffer { owner, terms }, at)
        .unwrap();
    let accept = GameCommand::AcceptOffer {
        negotiation: NegotiationId(1),
        version: 1,
    };
    game.handle(owner, accept, at).unwrap();
    (game, owner, buyer, street)
}

#[test]
fn when_the_time_is_up_the_wealthiest_player_wins() {
    let mut game = new_game_with(time_limit(), 3, 5);
    for _ in 0..40 {
        let command = game.autopilot(true).unwrap();
        game.handle(game.turn(), command, T0).unwrap();
    }
    assert_eq!(game.next_deadline(), Some(LIMIT));
    assert!(game.advance(LogicalTime(LIMIT.0 - 1)).is_empty());
    let worth: Vec<_> = (0..3).map(|id| game.net_worth(PlayerId(id))).collect();

    let events = game.advance(LIMIT);
    let (winner, reason, standings) = result(&events);
    assert_eq!(reason, FinishReason::TimeUp);
    assert_eq!(worth[usize::from(winner.0)], *worth.iter().max().unwrap());
    assert_eq!(standings.len(), 3);
    assert!(
        standings
            .windows(2)
            .all(|pair| pair[0].net_worth >= pair[1].net_worth)
    );
    assert_eq!(game.phase(), Phase::Finished { winner });
    assert!(game.advance(LogicalTime(LIMIT.0 * 2)).is_empty());
    assert_eq!(
        game.handle(winner, GameCommand::RollDice, LIMIT),
        Err(RuleError::MatchFinished.into())
    );
}

#[test]
fn a_deal_counts_only_if_its_window_closed_in_time() {
    // The window closes one second before the end, and nobody looked at the clock until later.
    let (mut game, _, buyer, street) = match_with_window(LogicalTime(LIMIT.0 - 21_000));
    let events = game.advance(LogicalTime(LIMIT.0 + 5_000));
    assert!(matches!(events[0], GameEvent::DealClosed { .. }));
    assert_eq!(result(&events).1, FinishReason::TimeUp);
    assert_eq!(owner_of(&game, street), Some(buyer));

    // This one would close one second after the end.
    let (mut game, owner, _, street) = match_with_window(LogicalTime(LIMIT.0 - 19_000));
    let events = game.advance(LogicalTime(LIMIT.0 + 5_000));
    assert_eq!(events.len(), 1);
    assert_eq!(owner_of(&game, street), Some(owner));
    assert!(game.negotiations().is_empty());
}

#[test]
fn net_worth_counts_streets_and_pending_debts() {
    let mut game = new_game(2, 3);
    play_until(&mut game, |game| {
        matches!(game.phase(), Phase::AwaitingPurchase { .. })
    });
    let buyer = game.turn();
    let before = game.net_worth(buyer);
    game.handle(buyer, GameCommand::BuyProperty, T0).unwrap();
    assert_eq!(
        game.net_worth(buyer),
        before,
        "cash became a street of the same value"
    );

    let find_debt = |seed| {
        let mut game = new_game(2, seed);
        let in_debt = |game: &Game| matches!(game.phase(), Phase::AwaitingPayment { .. });
        try_play_until(&mut game, in_debt).then_some(game)
    };
    let game = (0..500).find_map(find_debt).unwrap();
    let Phase::AwaitingPayment { debt } = game.phase() else {
        unreachable!()
    };
    let debtor = game.turn();
    let streets = owned_by(&game, debtor);
    let quotes = game.view_for(debtor, T0).properties;
    let assets = streets.iter().fold(game.balance(debtor), |total, id| {
        total.checked_add(quotes[id.index()].quote).unwrap()
    });
    let expected = assets.checked_sub(debt.amount).unwrap_or_default();
    assert_eq!(game.net_worth(debtor), expected);
}

#[test]
fn reaching_the_net_worth_goal_ends_the_match_at_once() {
    let goals = Goals {
        net_worth: Some(money(2_700_000)),
        ..Goals::default()
    };
    let mut game = new_game_with(goals, 2, 8);
    for _ in 0..2_000 {
        let command = game.autopilot(true).unwrap();
        let events = game.handle(game.turn(), command, T0).unwrap();
        if game.is_finished() {
            let (winner, reason, standings) = result(&events);
            assert_eq!(reason, FinishReason::NetWorth);
            assert_eq!(standings[0].player, winner);
            assert!(standings[0].net_worth >= money(2_700_000));
            return;
        }
        assert!((0..2).all(|id| game.net_worth(PlayerId(id)) < money(2_700_000)));
    }
    panic!("nobody reached the goal");
}

#[test]
fn owning_a_whole_neighborhood_can_win() {
    let goals = Goals {
        neighborhoods: Some(1),
        ..Goals::default()
    };
    let finish = |seed| {
        let mut game = new_game_with(goals, 2, seed);
        try_play_until(&mut game, |game| {
            assert!(
                game.is_finished() || (0..2).all(|id| game.whole_neighborhoods(PlayerId(id)) == 0),
                "the match went on after somebody met the goal"
            );
            false
        });
        let Phase::Finished { winner } = game.phase() else {
            return None;
        };
        (game.whole_neighborhoods(winner) == 1).then_some(())
    };
    assert!((0..100).find_map(finish).is_some());
}

#[test]
fn impossible_or_instant_goals_are_refused() {
    let refused: Result<Game, GameError> = Err(RuleError::InvalidGoals.into());
    let start = |goals| Game::new(content(), goals, &[PlayerId(0), PlayerId(1)], 1);
    let none = Goals::default();
    for goals in [
        Goals {
            time_limit_ms: Some(1),
            ..none
        },
        Goals {
            time_limit_ms: Some(u64::MAX),
            ..none
        },
        Goals {
            net_worth: Some(content().rules.starting_cash),
            ..none
        },
        Goals {
            neighborhoods: Some(0),
            ..none
        },
        Goals {
            neighborhoods: Some(9),
            ..none
        },
    ] {
        assert_eq!(start(goals), refused, "{goals:?}");
    }
    assert!(start(none).is_ok());
    assert!(start(content().rules.default_goals).is_ok());
}

#[test]
fn an_exact_tie_goes_to_whoever_plays_later() {
    let mut game = new_game_with(time_limit(), 4, 1);
    let events = game.advance(LIMIT);
    assert_eq!(result(&events).0, PlayerId(3));
}
