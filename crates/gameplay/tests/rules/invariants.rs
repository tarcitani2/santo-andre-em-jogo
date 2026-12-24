//! Many random matches. Every step checks conservation of money, ownership and atomicity.

use crate::common::{board, rules};
use sa_gameplay::simulation::play_match;

#[test]
fn random_matches_never_break_an_invariant() {
    let (board, rules) = (board(), rules());
    let (mut deals, mut refused, mut finished) = (0, 0, 0);
    for seed in 0..300 {
        let players = 2 + (seed % 5) as u8;
        let report = play_match(board.clone(), rules.clone(), players, seed, 400)
            .unwrap_or_else(|error| panic!("seed {seed}: {error}"));
        deals += report.deals;
        refused += report.refused_commands;
        finished += u32::from(report.winner.is_some());
    }
    assert!(
        deals > 100 && refused > 100 && finished > 30,
        "{deals} {refused} {finished}"
    );
}

#[test]
fn a_seed_replays_the_same_match() {
    let run = || play_match(board(), rules(), 4, 99, 400).unwrap();
    assert_eq!(run(), run());
}
