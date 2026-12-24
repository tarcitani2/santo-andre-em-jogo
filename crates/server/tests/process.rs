//! The shipped executable as a separate process, managed the way the game does it.

#![allow(clippy::expect_used, clippy::panic, clippy::unwrap_used)]

use std::io::{BufRead, BufReader, Write};
use std::net::TcpStream;
use std::process::{Child, Command, Stdio};
use std::time::{Duration, Instant};

use sa_net_client::{Connection, ConnectionEvent};
use sa_protocol::{Entry, ServerMessage};

struct Server {
    process: Child,
    address: String,
}

impl Server {
    fn start(config: &str) -> Self {
        let mut process = Command::new(env!("CARGO_BIN_EXE_santo-andre-server"))
            .arg("--managed")
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .spawn()
            .unwrap();
        writeln!(process.stdin.as_mut().unwrap(), "{config}").unwrap();
        let mut line = String::new();
        BufReader::new(process.stdout.take().unwrap())
            .read_line(&mut line)
            .unwrap();
        let ready: serde_json::Value = serde_json::from_str(&line).unwrap();
        assert_eq!(ready["event"], "listening");
        Self {
            process,
            address: ready["address"].as_str().unwrap().into(),
        }
    }

    fn connect(&self, entry: Entry) -> ServerMessage {
        let mut client = Connection::open(self.address.clone(), entry);
        match client.wait(Duration::from_secs(5)) {
            Some(ConnectionEvent::Message(message)) => *message,
            other => panic!("expected a message, got {other:?}"),
        }
    }

    fn wait_exit(&mut self) -> Option<i32> {
        let deadline = Instant::now() + Duration::from_secs(5);
        while Instant::now() < deadline {
            if let Some(status) = self.process.try_wait().unwrap() {
                return status.code();
            }
            std::thread::sleep(Duration::from_millis(20));
        }
        self.process.kill().unwrap();
        panic!("the server outlived its parent pipe");
    }
}

#[test]
fn t13_closing_the_pipe_ends_the_server_and_nothing_is_remembered() {
    let config = r#"{"port":0,"room_name":"Sala da Ana","password":"p","host_token":"h"}"#;
    let mut first = Server::start(config);
    let join = Entry::Join {
        name: "Ana".into(),
        password: None,
        host_token: Some("h".into()),
        appearance: None,
        color: None,
    };
    let ServerMessage::Welcome {
        session_token,
        room,
        ..
    } = first.connect(join)
    else {
        panic!("the host was not seated");
    };
    assert_eq!(room.name, "Sala da Ana");

    drop(first.process.stdin.take());
    assert_eq!(first.wait_exit(), Some(0));
    assert!(
        TcpStream::connect(&first.address).is_err(),
        "the port is still open"
    );

    let mut second = Server::start(config);
    let ServerMessage::Closing { code, .. } = second.connect(Entry::Resume { session_token })
    else {
        panic!("a session survived the server");
    };
    assert_eq!(code, "unknown_session");
    drop(second.process.stdin.take());
    assert_eq!(second.wait_exit(), Some(0));
}

#[test]
fn an_invalid_configuration_fails_without_echoing_it() {
    let mut process = Command::new(env!("CARGO_BIN_EXE_santo-andre-server"))
        .arg("--managed")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .unwrap();
    writeln!(
        process.stdin.take().unwrap(),
        r#"{{"password":"abacaxi","max_players":"x"}}"#
    )
    .unwrap();
    let output = process.wait_with_output().unwrap();
    assert_eq!(output.status.code(), Some(1));
    assert!(output.stdout.is_empty());
    assert!(!String::from_utf8_lossy(&output.stderr).contains("abacaxi"));
}
