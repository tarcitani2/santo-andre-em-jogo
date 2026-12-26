//! Real files in a folder of their own.

#![allow(clippy::expect_used, clippy::unwrap_used)]

use std::fs::{self, File};
use std::path::PathBuf;
use std::time::Duration;

use sa_updater::apply;

/// An installation with two files and a new version of both.
fn folders(name: &str) -> (PathBuf, PathBuf) {
    let root = PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = fs::remove_dir_all(&root);
    let (install, staging) = (root.join("jogo"), root.join("jogo/atualizacao"));
    fs::create_dir_all(&staging).unwrap();
    for file in ["jogo.exe", "jogo.pck"] {
        fs::write(install.join(file), "velho").unwrap();
        fs::write(staging.join(file), "novo").unwrap();
    }
    (install, staging)
}

fn read(path: PathBuf) -> String {
    fs::read_to_string(path).unwrap()
}

#[test]
fn every_file_is_swapped_and_the_old_one_waits() {
    let (install, staging) = folders("troca");
    fs::write(staging.join("extra.dll"), "novo").unwrap();
    apply(&staging, &install, Duration::ZERO).unwrap();
    for file in ["jogo.exe", "jogo.pck", "extra.dll"] {
        assert_eq!(read(install.join(file)), "novo");
    }
    assert_eq!(read(install.join("jogo.pck.antigo")), "velho");
}

#[cfg(windows)]
#[test]
fn a_game_that_does_not_close_keeps_everything_as_it_was() {
    use std::os::windows::fs::OpenOptionsExt;
    let (install, staging) = folders("aberto");
    // Only reading is shared, as Windows does with a program that is running.
    let running = File::options()
        .read(true)
        .share_mode(1)
        .open(install.join("jogo.pck"))
        .unwrap();
    assert!(apply(&staging, &install, Duration::from_millis(300)).is_err());
    drop(running);
    for file in ["jogo.exe", "jogo.pck"] {
        assert_eq!(read(install.join(file)), "velho");
    }
}

#[test]
fn an_empty_or_strange_download_changes_nothing() {
    let (install, staging) = folders("estranho");
    fs::create_dir(staging.join("pasta")).unwrap();
    assert!(apply(&staging, &install, Duration::ZERO).is_err());
    assert_eq!(read(install.join("jogo.exe")), "velho");
    fs::remove_dir_all(&staging).unwrap();
    fs::create_dir(&staging).unwrap();
    assert!(apply(&staging, &install, Duration::ZERO).is_err());
}
