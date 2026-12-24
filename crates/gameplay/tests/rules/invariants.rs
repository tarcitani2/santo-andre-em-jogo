//! Many random matches. Every step checks conservation of money, ownership and atomicity.

use crate::common::{board, money, rules};
use sa_gameplay::{FinishReason, Goals, simulation::play_match};

#[test]
fn random_matches_never_break_an_invariant() {
    let (board, rules) = (board(), rules());
    let (mut deals, mut refused, mut finished, mut by_goal) = (0, 0, 0, 0);
    for seed in 0..300 {
        let players = 2 + (seed % 5) as u8;
        // A third of the matches can also end by wealth or by neighbourhoods.
        let goals = Goals {
            net_worth: (seed % 3 == 0).then(|| money(5_000_000)),
            neighborhoods: (seed % 3 == 0).then_some(1),
            ..Goals::default()
        };
        let report = play_match(board.clone(), rules.clone(), goals, players, seed, 400)
            .unwrap_or_else(|error| panic!("seed {seed}: {error}"));
        deals += report.deals;
        refused += report.refused_commands;
        finished += u32::from(report.winner.is_some());
        by_goal += u32::from(
            report
                .reason
                .is_some_and(|it| it != FinishReason::LastStanding),
        );
    }
    assert!(
        deals > 100 && refused > 100 && finished > 30 && by_goal > 30,
        "{deals} {refused} {finished} {by_goal}"
    );
}

#[test]
fn a_seed_replays_the_same_match() {
    let run = || play_match(board(), rules(), Goals::default(), 4, 99, 400).unwrap();
    assert_eq!(run(), run());
}
