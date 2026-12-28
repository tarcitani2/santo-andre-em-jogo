use std::fs::File;
use std::io::{self, BufRead, BufReader, Write};
use std::path::Path;
use std::process::{Child, ChildStdin, Command, Stdio};
use std::sync::mpsc::{self, Receiver, TryRecvError};
use std::thread;
use std::time::{Duration, Instant};

use serde_json::Value;

/// How long the game waits for a clean exit before ending the process by force.
const STOP_TIMEOUT: Duration = Duration::from_secs(4);

/// The server process started by this game. It ends when its input pipe closes, so it
/// cannot survive the game, not even a crash.
#[derive(Debug)]
pub struct HostedServer {
    process: Child,
    pipe: Option<ChildStdin>,
    address: Receiver<Option<(String, Option<String>)>>,
}

#[derive(Debug, PartialEq, Eq)]
pub enum Startup {
    Pending,
    Ready {
        address: String,
        web_address: Option<String>,
    },
    Failed,
}

impl HostedServer {
    /// Launches the executable and hands it the configuration through the pipe.
    pub fn start(executable: &Path, log: &Path, config: &Value) -> io::Result<Self> {
        let mut command = Command::new(executable);
        command
            .arg("--managed")
            .stdin(Stdio::piped())
            .stdout(Stdio::piped());
        command.stderr(File::create(log).map_or_else(|_| Stdio::null(), Stdio::from));
        hide_console(&mut command);
        let mut process = command.spawn()?;
        let mut pipe = process.stdin.take();
        if let Some(pipe) = pipe.as_mut() {
            writeln!(pipe, "{config}")?;
        }
        let (report, address) = mpsc::channel();
        if let Some(output) = process.stdout.take() {
            thread::spawn(move || {
                let mut line = String::new();
                let read = BufReader::new(output).read_line(&mut line);
                let _ = report.send(read.ok().and_then(|_| parse_listening(&line)));
            });
        }
        Ok(Self {
            process,
            pipe,
            address,
        })
    }

    pub fn startup(&self) -> Startup {
        match self.address.try_recv() {
            Ok(Some((address, web_address))) => Startup::Ready {
                address,
                web_address,
            },
            Err(TryRecvError::Empty) => Startup::Pending,
            Ok(None) | Err(TryRecvError::Disconnected) => Startup::Failed,
        }
    }

    /// Asks for a clean exit without waiting for it.
    pub fn request_stop(&mut self) {
        self.pipe = None;
    }

    /// `Some(true)` once the process ended by itself without errors.
    pub fn exited(&mut self) -> Option<bool> {
        self.process
            .try_wait()
            .ok()
            .flatten()
            .map(|status| status.success())
    }

    /// Stops the process and waits for it. Returns whether it ended cleanly.
    pub fn stop(mut self) -> bool {
        self.request_stop();
        let deadline = Instant::now() + STOP_TIMEOUT;
        while Instant::now() < deadline {
            if let Some(clean) = self.exited() {
                return clean;
            }
            thread::sleep(Duration::from_millis(10));
        }
        let _ = self.process.kill();
        let _ = self.process.wait();
        false
    }
}

fn parse_listening(line: &str) -> Option<(String, Option<String>)> {
    let message: Value = serde_json::from_str(line).ok()?;
    let address = message.get("address")?.as_str()?.to_owned();
    let web_address = message
        .get("web_address")
        .and_then(Value::as_str)
        .map(str::to_owned);
    Some((address, web_address))
}

#[cfg(windows)]
fn hide_console(command: &mut Command) {
    use std::os::windows::process::CommandExt;
    const CREATE_NO_WINDOW: u32 = 0x0800_0000;
    command.creation_flags(CREATE_NO_WINDOW);
}

#[cfg(not(windows))]
fn hide_console(_: &mut Command) {}
