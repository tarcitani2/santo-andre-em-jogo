//! The last step of an update. The game downloads and checks the new files, starts this program
//! and closes, because Windows does not let a running program replace itself.

use std::fs::{self, OpenOptions};
use std::io;
use std::path::{Path, PathBuf};
use std::thread;
use std::time::{Duration, Instant};

/// Old files wait with this ending until the next start of the game, which deletes them.
pub const OLD: &str = "antigo";
const PAUSE: Duration = Duration::from_millis(200);

/// Puts every file of `staging` in the place of the one with the same name in `install`, or
/// leaves the installation as it was. Waits up to `patience` for the game to close.
pub fn apply(staging: &Path, install: &Path, patience: Duration) -> io::Result<Vec<PathBuf>> {
    let mut names = Vec::new();
    for entry in fs::read_dir(staging)? {
        let entry = entry?;
        if !entry.file_type()?.is_file() {
            return Err(io::Error::other("the staging folder has more than files"));
        }
        names.push(entry.file_name());
    }
    if names.is_empty() {
        return Err(io::Error::other("nothing to install"));
    }
    let me = std::env::current_exe().ok();
    let targets: Vec<PathBuf> = names.iter().map(|name| install.join(name)).collect();
    wait_until_free(
        targets
            .iter()
            .filter(|target| target.exists() && Some(*target) != me.as_ref()),
        patience,
    )?;
    let mut swapped: Vec<&PathBuf> = Vec::new();
    for (name, target) in names.iter().zip(&targets) {
        if let Err(error) = swap(&staging.join(name), target) {
            for target in swapped {
                // Best effort: whatever fails here was already failing.
                let _ = fs::remove_file(target);
                let _ = fs::rename(old_of(target), target);
            }
            return Err(error);
        }
        swapped.push(target);
    }
    Ok(targets)
}

fn swap(new: &Path, target: &Path) -> io::Result<()> {
    let old = old_of(target);
    if old.exists() {
        fs::remove_file(&old)?;
    }
    if target.exists() {
        fs::rename(target, &old)?;
    }
    fs::rename(new, target).inspect_err(|_| {
        let _ = fs::rename(&old, target);
    })
}

fn old_of(target: &Path) -> PathBuf {
    let mut name = target.as_os_str().to_owned();
    name.push(".");
    name.push(OLD);
    name.into()
}

/// A file of a program that is still running cannot be opened to write.
fn wait_until_free<'a>(
    targets: impl Iterator<Item = &'a PathBuf>,
    patience: Duration,
) -> io::Result<()> {
    let deadline = Instant::now() + patience;
    for target in targets {
        while let Err(error) = OpenOptions::new().append(true).open(target) {
            if Instant::now() >= deadline {
                return Err(error);
            }
            thread::sleep(PAUSE);
        }
    }
    Ok(())
}
