//! Arranged tables must be tables that a match could reach.

use sa_domain::GameRng;

use super::*;
use crate::{Building, RuleError, TableChange, WorksKind, simulation};

fn arrange(game: &mut Game, change: &TableChange) -> Result<Vec<GameEvent>, GameError> {
    let before = game.clone();
    let result = game.arrange(change);
    if result.is_err() {
        assert_eq!(
            *game, before,
            "{change:?} was refused and changed the state"
        );
    }
    if let Err(problem) = game.check_invariants() {
        panic!("{change:?}: {problem}");
    }
    result
}

/// Anything at all, including what makes no sense.
fn random_change(game: &Game, rng: &mut GameRng) -> TableChange {
    let player = PlayerId(rng.below(4) as u8);
    let property = PropertyId(rng.below(29) as u8);
    let space = rng.below(41) as usize;
    let cards: Vec<_> = game.content.chance.ids().collect();
    let card = cards[rng.below(cards.len() as u64) as usize];
    let code = game.content.chance.get(card).unwrap().code.clone();
    match rng.below(12) {
        0 => TableChange::Cash {
            player,
            amount: money(rng.below(3_000_000) as i64),
        },
        1 | 2 => TableChange::Owner {
            property,
            owner: (rng.below(5) > 0).then_some(player),
        },
        3 => TableChange::Works {
            property,
            building: (rng.below(4) > 0).then_some(Building {
                kind: WorksKind::Commercial,
                level: rng.below(5) as u8,
            }),
        },
        4 => TableChange::Card { player, code },
        5 => TableChange::Place { player, space },
        6 => TableChange::Land { space },
        7 => TableChange::Draw { code },
        8 => TableChange::CityEvent {
            code: game.content.events[rng.below(game.content.events.len() as u64) as usize]
                .code
                .clone(),
        },
        9 => TableChange::Jail {
            player,
            jailed: rng.below(2) == 0,
        },
        10 => TableChange::Turn { player },
        _ => TableChange::NextDice {
            dice: [rng.below(8) as u8, 3],
        },
    }
}

#[test]
fn any_mix_of_changes_and_moves_keeps_the_table_possible() {
    for seed in 0..40 {
        let mut rng = GameRng::from_seed(seed);
        let mut game = table();
        for stuck in 0..300 {
            let mind = simulation::Mind {
                stuck,
                ..Default::default()
            };
            let change = random_change(&game, &mut rng);
            let _ = arrange(&mut game, &change);
            for player in [ANA, BIA, CAIO] {
                let answer = simulation::bot_answer(&game, player, mind, &mut rng)
                    .or_else(|| simulation::bot_offer(&game, player, mind, &mut rng));
                if let Some(command) = answer {
                    let _ = game.run(player, command);
                }
            }
            if let Some(command) = simulation::bot_turn(&game, mind, &mut rng) {
                let _ = game.run(game.turn, command);
            }
            if game.is_finished() {
                break;
            }
        }
    }
}

#[test]
fn the_next_roll_shows_the_chosen_dice() {
    let mut game = table();
    for dice in [[1, 1], [6, 2], [3, 5]] {
        arrange(&mut game, &TableChange::Turn { player: ANA }).unwrap();
        arrange(&mut game, &TableChange::NextDice { dice }).unwrap();
        game.run(ANA, GameCommand::RollDice).unwrap();
        assert_eq!(game.last_dice, Some(dice));
    }
    let impossible = TableChange::NextDice { dice: [0, 7] };
    assert!(arrange(&mut game, &impossible).is_err());
}

#[test]
fn landing_applies_the_space_and_a_drawn_card_is_the_one_asked() {
    let mut game = table();
    let property = street(3, 0);
    let space = game.content.board.properties()[property.index()].space;
    arrange(&mut game, &TableChange::Land { space }).unwrap();
    assert_eq!(game.phase, Phase::AwaitingPurchase { property });

    let owner = Some(BIA);
    arrange(&mut game, &TableChange::Owner { property, owner }).unwrap();
    let poor = TableChange::Cash {
        player: ANA,
        amount: Money::ZERO,
    };
    arrange(&mut game, &poor).unwrap();
    arrange(&mut game, &TableChange::Land { space }).unwrap();
    assert!(matches!(game.phase, Phase::AwaitingPayment { debt } if debt.creditor == owner));

    let code = "flagrante".to_owned();
    arrange(&mut game, &TableChange::Draw { code }).unwrap();
    assert!(game.player(ANA).unwrap().jailed.is_some());
}

#[test]
fn a_full_hand_only_grows_by_drawing() {
    let mut game = table();
    let give = |code: &str| TableChange::Card {
        player: ANA,
        code: code.into(),
    };
    for code in ["ta_no_papel", "propaganda", "passe_livre"] {
        arrange(&mut game, &give(code)).unwrap();
    }
    assert_eq!(
        arrange(&mut game, &give("habeas_corpus")),
        Err(RuleError::HandFull.into())
    );
    let code = "habeas_corpus".to_owned();
    arrange(&mut game, &TableChange::Draw { code }).unwrap();
    assert_eq!(game.phase, Phase::AwaitingDiscard);
    // Moving the turn away cannot leave four cards behind.
    arrange(&mut game, &TableChange::Turn { player: BIA }).unwrap();
    assert_eq!(game.player(ANA).unwrap().hand.len(), 3);
}
