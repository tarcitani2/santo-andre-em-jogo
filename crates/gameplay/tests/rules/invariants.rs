//! Many random matches. Every step checks conservation of money, ownership and atomicity.

use crate::common::{content, money};
use sa_domain::Money;
use sa_gameplay::simulation::{Setup, play_match};
use sa_gameplay::{FinishReason, Goals};

const ALONE: Setup = Setup {
    goals: Goals {
        time_limit_ms: None,
        net_worth: None,
        neighborhoods: None,
    },
    players: 4,
    seed: 99,
    max_turns: 400,
    reserve: Money::ZERO,
    removals: false,
};

#[test]
fn random_matches_never_break_an_invariant() {
    let content = content();
    let (mut finished, mut by_goal) = (0, 0);
    let mut used = [0; 15];
    for seed in 0..360 {
        // A third of the matches can also end by wealth or by neighbourhoods.
        let has_goals = seed % 3 == 0;
        let setup = Setup {
            goals: Goals {
                net_worth: has_goals.then(|| money(5_000_000)),
                neighborhoods: has_goals.then_some(1),
                ..Goals::default()
            },
            players: 2 + (seed % 5) as u8,
            seed,
            // Some tables keep money in the pocket, and go broke much later.
            reserve: money(if seed % 4 == 3 { 400_000 } else { 0 }),
            removals: seed % 4 == 1,
            ..ALONE
        };
        let report = play_match(content.clone(), setup)
            .unwrap_or_else(|error| panic!("seed {seed}: {error}"));
        finished += u32::from(report.winner.is_some());
        by_goal += u32::from(
            report
                .reason
                .is_some_and(|it| it != FinishReason::LastStanding),
        );
        let counters = [
            report.deals,
            report.works,
            report.permits,
            report.bank_loans,
            report.private_loans,
            report.renegotiations,
            report.foreclosures,
            report.sabotages,
            report.defenses,
            report.city_events,
            report.arrests,
            report.shares_paid,
            report.waived_rents,
            report.removals,
            report.refused_commands,
        ];
        for (total, count) in used.iter_mut().zip(counters) {
            *total += count;
        }
    }
    assert!(finished > 100 && by_goal > 30, "{finished} {by_goal}");
    // Rules that nobody used were not tested.
    assert!(used.iter().all(|&total| total >= 20), "{used:?}");
}

#[test]
fn a_seed_replays_the_same_match() {
    let run = || play_match(content(), ALONE).unwrap();
    assert_eq!(run(), run());
}
