//! Real sockets on this machine's loopback, with the server inside the test process.

#![allow(clippy::expect_used, clippy::panic, clippy::unwrap_used)]

use std::io::{Read, Write};
use std::net::{SocketAddr, TcpListener, TcpStream};
use std::thread;
use std::time::{Duration, Instant};

use sa_domain::PlayerId;
use sa_gameplay::{Content, GameCommand, Phase, PlayerView};
use sa_net_client::{CloseCause, Connection, ConnectionEvent};
use sa_protocol::{
    Entry, FrameDecoder, MAX_SERVER_FRAME, PROTOCOL_VERSION, RoomCommand, ServerMessage,
};
use sa_server::config::ServerConfig;
use sa_server::net;
use sa_server::room::Room;

const PATIENCE: Duration = Duration::from_secs(5);

fn start_server(config: ServerConfig) -> SocketAddr {
    let (report, address) = std::sync::mpsc::channel();
    thread::spawn(move || {
        let entropy = Box::new(|| getrandom::u64().unwrap());
        let room = Room::new(config.clone(), Content::embedded().unwrap(), entropy);
        let runtime = tokio::runtime::Builder::new_current_thread()
            .enable_all()
            .build()
            .unwrap();
        runtime.block_on(async {
            let listener = net::bind(&config).await.unwrap();
            report.send(listener.local_addr().unwrap()).unwrap();
            net::serve(listener, None, room, std::future::pending()).await;
        });
    });
    address.recv_timeout(PATIENCE).unwrap()
}

fn any_port() -> ServerConfig {
    ServerConfig {
        port: 0,
        ..ServerConfig::default()
    }
}

fn join(address: SocketAddr, name: &str) -> Connection {
    let entry = Entry::Join {
        name: name.into(),
        password: None,
        host_token: None,
        character: None,
    };
    Connection::open(address.to_string(), entry)
}

/// Waits for the first message that `pick` accepts, skipping the others.
fn wait_for<T>(client: &mut Connection, pick: impl Fn(&ServerMessage) -> Option<T>) -> T {
    let deadline = Instant::now() + PATIENCE;
    while let Some(event) = client.wait(deadline.saturating_duration_since(Instant::now())) {
        match event {
            ConnectionEvent::Message(message) => {
                if let Some(found) = pick(&message) {
                    return found;
                }
            }
            ConnectionEvent::Closed(cause) => panic!("closed: {cause:?}"),
        }
    }
    panic!("nothing arrived in time");
}

fn view_in(message: &ServerMessage) -> Option<PlayerView> {
    match message {
        ServerMessage::MatchStarted { start } => Some(start.view.clone()),
        ServerMessage::MatchUpdated { view, .. } => Some(view.as_ref().clone()),
        _ => None,
    }
}

fn token_in(message: &ServerMessage) -> Option<String> {
    match message {
        ServerMessage::Welcome { session_token, .. } => Some(session_token.clone()),
        _ => None,
    }
}

/// Sends raw bytes and returns the farewell code, if the server gives one before closing.
fn farewell_after(address: SocketAddr, bytes: &[u8]) -> Option<String> {
    let mut stream = TcpStream::connect(address).unwrap();
    stream.set_read_timeout(Some(PATIENCE * 2)).unwrap();
    let _ = stream.write_all(bytes);
    let mut received = Vec::new();
    let _ = stream.read_to_end(&mut received);
    let mut decoder = FrameDecoder::new(MAX_SERVER_FRAME);
    decoder.push(&received);
    let mut last = None;
    while let Ok(Some(frame)) = decoder.next_frame() {
        last = Some(frame);
    }
    match serde_json::from_slice(&last?).unwrap() {
        ServerMessage::Closing { code, .. } => Some(code),
        other => panic!("expected a farewell, got {other:?}"),
    }
}

fn frame(json: &str) -> Vec<u8> {
    let mut bytes = (json.len() as u32).to_be_bytes().to_vec();
    bytes.extend_from_slice(json.as_bytes());
    bytes
}

#[test]
fn two_clients_play_and_stay_in_sync() {
    let address = start_server(any_port());
    let mut ana = join(address, "Ana");
    wait_for(&mut ana, token_in);
    let mut bia = join(address, "Bia");
    wait_for(&mut bia, token_in);
    bia.send(RoomCommand::SetReady { ready: true });
    wait_for(&mut ana, |message| match message {
        ServerMessage::RoomChanged { room } => room.members.get(1)?.ready.then_some(()),
        _ => None,
    });
    ana.send(RoomCommand::StartMatch);

    let mut views = [wait_for(&mut ana, view_in), wait_for(&mut bia, view_in)];
    for _ in 0..40 {
        let [mine, theirs] = &views;
        assert_eq!(mine.turn, theirs.turn);
        let titles = |view: &PlayerView| -> Vec<_> {
            let titles = view.properties.iter();
            titles.map(|it| (it.owner, it.quote, it.rent)).collect()
        };
        assert_eq!(titles(mine), titles(theirs));
        assert_eq!(mine.players, theirs.players);
        let active = usize::from(mine.turn.0);
        let view = &views[active];
        let command = match view.phase {
            Phase::AwaitingRoll | Phase::AwaitingFare { .. } => GameCommand::RollDice,
            Phase::AwaitingPurchase { property }
                if view.my_cash >= view.properties[property.index()].quote =>
            {
                GameCommand::BuyProperty
            }
            Phase::AwaitingPurchase { .. } => GameCommand::DeclinePurchase,
            Phase::AwaitingEndTurn => GameCommand::EndTurn,
            Phase::AwaitingDiscard => GameCommand::DiscardCard {
                card: view.my_cards[0].id,
            },
            Phase::AwaitingPayment { .. } | Phase::Finished { .. } => break,
        };
        let command = Box::new(command);
        [&mut ana, &mut bia][active].send(RoomCommand::Play { command });
        views = [wait_for(&mut ana, view_in), wait_for(&mut bia, view_in)];
    }
    assert!(
        views[0]
            .properties
            .iter()
            .any(|property| property.owner.is_some())
    );
}

#[test]
fn a_dropped_client_takes_its_seat_back() {
    let address = start_server(any_port());
    let mut ana = join(address, "Ana");
    wait_for(&mut ana, token_in);
    let mut bia = join(address, "Bia");
    let token = wait_for(&mut bia, token_in);
    bia.send(RoomCommand::SetReady { ready: true });
    thread::sleep(Duration::from_millis(100));
    ana.send(RoomCommand::StartMatch);
    wait_for(&mut bia, view_in);
    drop(bia);
    let paused = |message: &ServerMessage| match message {
        ServerMessage::RoomChanged { room } => room.pause.clone(),
        _ => None,
    };
    assert_eq!(wait_for(&mut ana, paused).waiting_for, PlayerId(1));

    let mut back = Connection::open(
        address.to_string(),
        Entry::Resume {
            session_token: token,
        },
    );
    let me = wait_for(&mut back, |message| match message {
        ServerMessage::Welcome {
            me,
            current_match: Some(_),
            ..
        } => Some(*me),
        _ => None,
    });
    assert_eq!(me, PlayerId(1));
}

#[test]
fn hostile_connections_are_refused_and_the_server_survives() {
    let address = start_server(any_port());
    let hello = &format!(
        r#"{{"type":"hello","protocol":{PROTOCOL_VERSION},"entry":{{"kind":"join","name":"Eva","password":null,"host_token":null}}}}"#
    );
    let malformed = Some("malformed_message".to_string());

    let attacks: Vec<(Vec<u8>, Option<String>)> = vec![
        (
            b"GET / HTTP/1.1\r\nHost: x\r\n\r\n".to_vec(),
            malformed.clone(),
        ),
        (u32::MAX.to_be_bytes().to_vec(), malformed.clone()),
        (frame("{}"), malformed.clone()),
        (frame(r#"{"type":"ping"}"#), malformed.clone()),
        (
            frame(&hello.replace(&format!(":{PROTOCOL_VERSION},"), ":999,")),
            Some("incompatible_protocol".into()),
        ),
        ([frame(hello), frame(hello)].concat(), malformed.clone()),
        // Says nothing: the server must not wait forever.
        (Vec::new(), malformed),
    ];
    let threads: Vec<_> = attacks
        .into_iter()
        .map(|(bytes, expected)| {
            thread::spawn(move || {
                let code = farewell_after(address, &bytes);
                assert_eq!(code, expected, "{}", String::from_utf8_lossy(&bytes));
            })
        })
        .collect();
    for thread in threads {
        thread.join().unwrap();
    }

    let flood: Vec<u8> = std::iter::once(frame(&hello.replace("Eva", "Rui")))
        .chain((0..200).map(|_| frame(r#"{"type":"ping"}"#)))
        .flatten()
        .collect();
    assert_eq!(farewell_after(address, &flood), Some("rate_limited".into()));

    let mut ana = join(address, "Ana");
    wait_for(&mut ana, token_in);
}

#[test]
fn a_busy_port_is_replaced_by_a_free_one() {
    let occupied = TcpListener::bind("127.0.0.1:0").unwrap();
    let port = occupied.local_addr().unwrap().port();
    let address = start_server(ServerConfig {
        port,
        ..ServerConfig::default()
    });
    assert_ne!(address.port(), port);
    wait_for(&mut join(address, "Ana"), token_in);
}

#[test]
fn connection_failures_are_reported() {
    let closed = |mut client: Connection| client.wait(Duration::from_secs(8));
    let entry = || Entry::Resume {
        session_token: "x".into(),
    };
    let invalid = Connection::open("isto não é um endereço".into(), entry());
    assert_eq!(
        closed(invalid),
        Some(ConnectionEvent::Closed(CloseCause::InvalidAddress))
    );
    // A reserved port. One picked as free could be taken by another test meanwhile.
    let nobody = Connection::open("127.0.0.1:1".into(), entry());
    assert_eq!(
        closed(nobody),
        Some(ConnectionEvent::Closed(CloseCause::Unreachable))
    );
}
