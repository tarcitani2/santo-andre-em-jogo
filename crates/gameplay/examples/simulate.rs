//! Headless matches for balancing:
//! `simulate [matches] [players] [max_turns] [net worth in millions] [neighbourhoods]
//! [reserve in thousands] [train]`. Zero turns a goal off, and one brings the Christmas train. Players without a reserve are impulsive.

use std::error::Error;
use std::sync::Arc;
use std::time::Instant;

use sa_domain::Money;
use sa_gameplay::simulation::{MatchReport, Setup, play_match};
use sa_gameplay::{Content, FinishReason, Goals};

fn main() -> Result<(), Box<dyn Error>> {
    let mut args = std::env::args().skip(1);
    let mut next = |default: u32| args.next().map_or(Ok(default), |text| text.parse::<u32>());
    let (matches, players, max_turns) = (next(1_000)?.max(1), next(4)?, next(1_000)?);
    let (millions, neighborhoods, reserve) = (next(0)?, next(0)?, next(0)?);
    let goals = Goals {
        net_worth: Some(Money::from_cents(i64::from(millions) * 100_000_000)?)
            .filter(|goal| !goal.is_zero()),
        neighborhoods: Some(u8::try_from(neighborhoods)?).filter(|&goal| goal > 0),
        ..Goals::default()
    };

    let has_train = next(0)? > 0;
    let content = Content::embedded()?;
    let content = Arc::new(if has_train {
        content.with_train()
    } else {
        content
    });
    let started = Instant::now();
    let mut reports = Vec::new();
    for seed in 0..matches {
        let setup = Setup {
            goals,
            players: u8::try_from(players)?,
            seed: seed.into(),
            max_turns,
            reserve: Money::from_cents(i64::from(reserve) * 100_000)?,
            removals: false,
        };
        reports.push(play_match(Arc::clone(&content), setup)?);
    }
    let elapsed = started.elapsed();
    println!("partidas: {matches} | jogadores: {players} | limite de turnos: {max_turns}");
    print_endings(&reports);
    print_usage(&reports);
    println!(
        "tempo: {elapsed:.2?} ({:.0} partidas/s)",
        f64::from(matches) / elapsed.as_secs_f64()
    );
    Ok(())
}

fn print_endings(reports: &[MatchReport]) {
    let share = |wanted: &dyn Fn(&MatchReport) -> bool| {
        let count = reports.iter().filter(|it| wanted(it)).count();
        format!("{:.1}%", count as f64 * 100.0 / reports.len() as f64)
    };
    let by = |reason| share(&move |it: &MatchReport| it.reason == Some(reason));
    println!(
        "fim por falência: {} | patrimônio: {} | bairros: {} | sem fim: {}",
        by(FinishReason::LastStanding),
        by(FinishReason::NetWorth),
        by(FinishReason::Neighborhoods),
        share(&|it| it.reason.is_none())
    );
    let mut turns: Vec<u32> = reports.iter().map(|it| it.turns).collect();
    turns.sort_unstable();
    let at = |percent: usize| turns[(turns.len() - 1) * percent / 100];
    println!(
        "turnos: 10% até {} | metade até {} | 90% até {} | entre 120 e 260: {}",
        at(10),
        at(50),
        at(90),
        share(&|it| it.reason.is_some() && (120..=260).contains(&it.turns))
    );
    let mut ruins: Vec<u32> = reports.iter().filter_map(|it| it.first_ruin).collect();
    ruins.sort_unstable();
    if let (Some(early), Some(half)) = (ruins.get(ruins.len() / 10), ruins.get(ruins.len() / 2)) {
        println!("primeira falência: 10% até {early} | metade até {half}");
    }
    let seats = reports.iter().filter_map(|it| it.winner).map(|it| it.0);
    let wins: Vec<String> = (0..=seats.max().unwrap_or(0))
        .map(|seat| share(&move |it| it.winner.is_some_and(|winner| winner.0 == seat)))
        .collect();
    println!("vitórias por assento: {}", wins.join(" "));
}

fn print_usage(reports: &[MatchReport]) {
    let average = |name: &str, count: fn(&MatchReport) -> u32| {
        let total: u32 = reports.iter().map(count).sum();
        format!("{name} {:.1}", f64::from(total) / reports.len() as f64)
    };
    let usage = [
        average("acordos", |it| it.deals),
        average("obras", |it| it.works),
        average("vendas ao banco", |it| it.bank_sales),
        average("autorizações", |it| it.permits),
        average("empréstimos do banco", |it| it.bank_loans),
        average("entre jogadores", |it| it.private_loans),
        average("renegociações", |it| it.renegotiations),
        average("execuções", |it| it.foreclosures),
        average("sabotagens", |it| it.sabotages),
        average("defesas", |it| it.defenses),
        average("eventos", |it| it.city_events),
        average("prisões", |it| it.arrests),
        average("presentes", |it| it.gifts),
    ];
    println!("média por partida: {}", usage.join(", "));
    let ruins = [
        average("aluguel", |it| it.ruined_by.rent),
        average("banco", |it| it.ruined_by.bank_loan),
        average("amigo", |it| it.ruined_by.private_loan),
        average("imposto, carta ou fiança", |it| it.ruined_by.other),
    ];
    println!("falências por partida: {}", ruins.join(", "));
}
