//! Headless matches for balancing: `simulate [matches] [players] [max_turns]`.

use std::error::Error;
use std::sync::Arc;
use std::time::Instant;

use sa_gameplay::{Board, simulation::play_match};

fn main() -> Result<(), Box<dyn Error>> {
    let mut args = std::env::args().skip(1);
    let matches: u64 = args.next().map_or(Ok(1_000), |text| text.parse())?;
    let players: u8 = args.next().map_or(Ok(4), |text| text.parse())?;
    let max_turns: u32 = args.next().map_or(Ok(400), |text| text.parse())?;

    let board = Arc::new(Board::from_json(include_str!(
        "../../../data/board/prototype.json"
    ))?);
    let rules = Arc::new(serde_json::from_str(include_str!(
        "../../../data/economy/prototype.json"
    ))?);
    let started = Instant::now();
    let (mut finished, mut turns, mut deals) = (0u64, 0u64, 0u64);
    let mut wins = vec![0u64; usize::from(players)];
    for seed in 0..matches {
        let report = play_match(
            Arc::clone(&board),
            Arc::clone(&rules),
            players,
            seed,
            max_turns,
        )?;
        turns += u64::from(report.turns);
        deals += u64::from(report.deals);
        if let Some(winner) = report.winner {
            finished += 1;
            wins[usize::from(winner.0)] += 1;
        }
    }
    let elapsed = started.elapsed();
    println!("partidas: {matches} | jogadores: {players} | limite de turnos: {max_turns}");
    println!("terminaram por falência: {finished} | vitórias por assento: {wins:?}");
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
