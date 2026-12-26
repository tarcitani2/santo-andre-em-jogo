//! Many random matches. Every step checks conservation of money, ownership and atomicity.

use std::sync::Arc;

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

const MATCHES: u64 = 360;
const COUNTERS: usize = 19;

#[derive(Clone, Copy, Debug, Default)]
struct Totals {
    finished: u32,
    by_goal: u32,
    used: [u32; COUNTERS],
}

#[test]
fn random_matches_never_break_an_invariant() {
    let workers = std::thread::available_parallelism().map_or(4, |it| it.get().min(8)) as u64;
    let parts: Vec<Totals> = std::thread::scope(|scope| {
        let running: Vec<_> = (0..workers)
            .map(|first| scope.spawn(move || play_every(first, workers)))
            .collect();
        let finished = running.into_iter().map(|it| it.join().unwrap());
        finished.collect()
    });
    let mut all = Totals::default();
    for part in parts {
        all.finished += part.finished;
        all.by_goal += part.by_goal;
        for (total, count) in all.used.iter_mut().zip(part.used) {
            *total += count;
        }
    }
    assert!(all.finished > 100 && all.by_goal > 30, "{all:?}");
    // Rules that nobody used were not tested. Taking a collateral is the rarest of them.
    assert!(all.used.iter().all(|&total| total >= 10), "{all:?}");
}

/// One match out of `step`, so that each worker has its own.
fn play_every(first: u64, step: u64) -> Totals {
    let content = Arc::new(content().in_every_season());
    let mut totals = Totals::default();
    for seed in (first..MATCHES).step_by(step as usize) {
        // A third of the matches can also end by wealth or by neighbourhoods.
        let has_goals = seed % 3 == 0;
        let setup = Setup {
            goals: Goals {
                net_worth: has_goals.then(|| money(4_000_000)),
                neighborhoods: has_goals.then_some(1),
                ..Goals::default()
            },
            players: 2 + (seed % 7) as u8,
            seed,
            // Some tables keep money in the pocket, and go broke much later.
            reserve: money(if seed % 4 == 3 { 400_000 } else { 0 }),
            removals: seed % 4 == 1,
            ..ALONE
        };
        let report = play_match(content.clone(), setup)
            .unwrap_or_else(|error| panic!("seed {seed}: {error}"));
        totals.finished += u32::from(report.winner.is_some());
        totals.by_goal += u32::from(
            report
                .reason
                .is_some_and(|it| it != FinishReason::LastStanding),
        );
        let counters: [u32; COUNTERS] = [
            report.deals,
            report.works,
            report.bank_sales,
            report.permits,
            report.bank_loans,
            report.private_loans,
            report.renegotiations,
            report.paid_ahead,
            report.foreclosures,
            report.sabotages,
            report.defenses,
            report.city_events,
            report.arrests,
            report.shares_paid,
            report.waived_rents,
            report.gifts,
            report.covered_rents,
            report.removals,
            report.refused_commands,
        ];
        for (total, count) in totals.used.iter_mut().zip(counters) {
            *total += count;
        }
    }
    totals
}

#[test]
fn a_seed_replays_the_same_match() {
    let run = || play_match(content(), ALONE).unwrap();
    assert_eq!(run(), run());
}
