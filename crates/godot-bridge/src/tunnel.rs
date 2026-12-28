//! Optional `cloudflared` quick-tunnel child process for remote mobile HTTPS/WSS access.

use std::io::{self, BufRead, BufReader};
use std::path::Path;
use std::process::{Child, Command, Stdio};
use std::sync::mpsc::{self, Receiver, TryRecvError};
use std::thread;
use std::time::{Duration, Instant};

const START_TIMEOUT: Duration = Duration::from_secs(20);
const URL_PREFIX: &str = "https://";
const URL_SUFFIX: &str = ".trycloudflare.com";

#[derive(Debug, PartialEq, Eq)]
pub enum TunnelState {
    Ready(String),
    Failed(&'static str),
}

/// Manages a `cloudflared tunnel --url ...` child process and always terminates it on drop.
#[derive(Debug)]
pub struct TunnelProcess {
    process: Child,
    started: Instant,
    updates: Receiver<TunnelState>,
    ready_url: Option<String>,
    finished: bool,
}

impl TunnelProcess {
    pub fn start(executable: &Path, target_url: &str) -> io::Result<Self> {
        let mut command = Command::new(executable);
        command
            .args(["tunnel", "--url", target_url, "--no-autoupdate"])
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::piped());
        hide_console(&mut command);

        let mut process = command.spawn()?;
        let (sender, updates) = mpsc::channel();
        if let Some(stderr) = process.stderr.take() {
            thread::spawn(move || {
                let mut reader = BufReader::new(stderr);
                let mut line = String::new();
                let mut reported = false;
                loop {
                    line.clear();
                    match reader.read_line(&mut line) {
                        Ok(0) | Err(_) => break,
                        Ok(_) => {
                            if !reported && let Some(url) = extract_tunnel_url(&line) {
                                reported = true;
                                let _ = sender.send(TunnelState::Ready(url));
                            }
                        }
                    }
                }
                if !reported {
                    let _ = sender.send(TunnelState::Failed("tunnel_failed"));
                }
            });
        } else {
            let _ = sender.send(TunnelState::Failed("tunnel_failed"));
        }

        Ok(Self {
            process,
            started: Instant::now(),
            updates,
            ready_url: None,
            finished: false,
        })
    }

    /// Returns a state transition once ready, timed out, or exited.
    pub fn poll(&mut self) -> Option<TunnelState> {
        if self.finished {
            return None;
        }
        match self.updates.try_recv() {
            Ok(TunnelState::Ready(url)) => {
                self.ready_url = Some(url.clone());
                return Some(TunnelState::Ready(url));
            }
            Ok(TunnelState::Failed(code)) => {
                self.stop();
                return Some(TunnelState::Failed(code));
            }
            Err(TryRecvError::Disconnected) if self.ready_url.is_none() => {
                self.stop();
                return Some(TunnelState::Failed("tunnel_failed"));
            }
            Err(TryRecvError::Empty | TryRecvError::Disconnected) => {}
        }

        if let Ok(Some(_status)) = self.process.try_wait() {
            self.finished = true;
            self.ready_url = None;
            return Some(TunnelState::Failed("tunnel_failed"));
        }

        if self.ready_url.is_none() && self.started.elapsed() >= START_TIMEOUT {
            self.stop();
            return Some(TunnelState::Failed("tunnel_timeout"));
        }
        None
    }

    pub fn stop(&mut self) {
        self.ready_url = None;
        if !self.finished {
            let _ = self.process.kill();
            let _ = self.process.wait();
            self.finished = true;
        }
    }
}

impl Drop for TunnelProcess {
    fn drop(&mut self) {
        self.stop();
    }
}

fn extract_tunnel_url(line: &str) -> Option<String> {
    let mut rest = line;
    while let Some(start) = rest.find(URL_PREFIX) {
        let candidate = &rest[start..];
        let host_part = &candidate[URL_PREFIX.len()..];
        let end = host_part
            .find(|ch: char| !(ch.is_ascii_alphanumeric() || ch == '-' || ch == '.'))
            .unwrap_or(host_part.len());
        let host = &host_part[..end];
        if let Some(sub) = host.strip_suffix(URL_SUFFIX)
            && !sub.is_empty()
            && !sub.contains('.')
        {
            return Some(format!("{URL_PREFIX}{host}"));
        }
        rest = &candidate[URL_PREFIX.len()..];
    }
    None
}

#[cfg(windows)]
fn hide_console(command: &mut Command) {
    use std::os::windows::process::CommandExt;
    const CREATE_NO_WINDOW: u32 = 0x0800_0000;
    command.creation_flags(CREATE_NO_WINDOW);
}

#[cfg(not(windows))]
fn hide_console(_: &mut Command) {}
