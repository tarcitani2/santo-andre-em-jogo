//! `santo-andre-atualizador <staging folder> <game executable> <version>`: started by the game.
#![cfg_attr(windows, windows_subsystem = "windows")]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode};
use std::time::Duration;

const PATIENCE: Duration = Duration::from_secs(60);
const LOG: &str = "atualizacao.log";

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let [staging, game, version] = args.as_slice() else {
        return ExitCode::FAILURE;
    };
    let (staging, game) = (PathBuf::from(staging), PathBuf::from(game));
    let Some(install) = game.parent() else {
        return ExitCode::FAILURE;
    };
    let result = sa_updater::apply(&staging, install, PATIENCE);
    let note = match &result {
        Ok(files) => format!("{version}: {} arquivos trocados\n", files.len()),
        Err(error) => format!("{version}: nada foi trocado: {error}\n"),
    };
    // Nobody is looking. The log is what is left to understand a failure.
    let _ = fs::write(install.join(LOG), note);
    let _ = fs::remove_dir_all(&staging);
    if result.is_ok() {
        tell_windows(version);
    }
    // Even after a failure the game comes back, with the version that was there.
    match open(&game) {
        Ok(()) if result.is_ok() => ExitCode::SUCCESS,
        _ => ExitCode::FAILURE,
    }
}

fn open(game: &Path) -> std::io::Result<()> {
    let folder = game.parent().unwrap_or(game);
    Command::new(game).current_dir(folder).spawn().map(drop)
}

/// The version that the list of installed programs shows, if the installer registered the game.
#[cfg(windows)]
fn tell_windows(version: &str) {
    use std::os::windows::process::CommandExt;
    const KEY: &str = r"HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\SantoAndreEmJogo";
    const CREATE_NO_WINDOW: u32 = 0x0800_0000;
    let reg = |args: &[&str]| {
        let mut command = Command::new("reg");
        command.args(args).creation_flags(CREATE_NO_WINDOW).status()
    };
    let is_installed = reg(&["query", KEY]).is_ok_and(|status| status.success());
    if is_installed {
        let _ = reg(&["add", KEY, "/v", "DisplayVersion", "/d", version, "/f"]);
    }
}

#[cfg(not(windows))]
fn tell_windows(_: &str) {}
