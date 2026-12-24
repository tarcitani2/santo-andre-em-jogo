//! Headless matches for balancing:
//! `simulate [matches] [players] [max_turns] [net worth in millions] [neighbourhoods]`.
//! Zero turns a goal off.

use std::error::Error;
use std::sync::Arc;
use std::time::Instant;

use sa_domain::Money;
use sa_gameplay::{Board, FinishReason, Goals, simulation::play_match};

fn main() -> Result<(), Box<dyn Error>> {
    let mut args = std::env::args().skip(1);
    let matches: u64 = args.next().map_or(Ok(1_000), |text| text.parse())?;
    let players: u8 = args.next().map_or(Ok(4), |text| text.parse())?;
    let max_turns: u32 = args.next().map_or(Ok(400), |text| text.parse())?;

    let millions: i64 = args.next().map_or(Ok(0), |text| text.parse())?;
    let neighborhoods: u8 = args.next().map_or(Ok(0), |text| text.parse())?;
    let goals = Goals {
        net_worth: Some(Money::from_cents(millions.saturating_mul(100_000_000))?)
            .filter(|goal| !goal.is_zero()),
        neighborhoods: Some(neighborhoods).filter(|&goal| goal > 0),
        ..Goals::default()
    };

    let board = Arc::new(Board::from_json(include_str!(
        "../../../data/board/prototype.json"
    ))?);
    let rules = Arc::new(serde_json::from_str(include_str!(
        "../../../data/economy/prototype.json"
    ))?);
    let started = Instant::now();
    let (mut turns, mut deals) = (0u64, 0u64);
    let mut endings = [0u64; 3];
    let mut wins = vec![0u64; usize::from(players)];
    for seed in 0..matches {
        let report = play_match(
            Arc::clone(&board),
            Arc::clone(&rules),
            goals,
            players,
            seed,
            max_turns,
        )?;
        turns += u64::from(report.turns);
        deals += u64::from(report.deals);
        if let Some(winner) = report.winner {
            endings[match report.reason {
                Some(FinishReason::NetWorth) => 1,
                Some(FinishReason::Neighborhoods) => 2,
                _ => 0,
            }] += 1;
            wins[usize::from(winner.0)] += 1;
        }
    }
    let elapsed = started.elapsed();
    println!("partidas: {matches} | jogadores: {players} | limite de turnos: {max_turns}");
    println!(
        "fim por falência: {} | patrimônio: {} | bairros: {} | sem fim: {}",
        endings[0],
        endings[1],
        endings[2],
        matches - endings.iter().sum::<u64>()
    );
    println!("vitórias por assento: {wins:?}");
    println!(
        "média por partida: {} turnos, {} acordos",
        turns / matches,
        deals / matches
    );
    println!(
        "tempo: {elapsed:.2?} ({:.0} partidas/s)",
        matches as f64 / elapsed.as_secs_f64()
    );
    Ok(())
}
