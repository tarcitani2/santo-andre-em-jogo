//! Integration tests for HTTP/1.1 static files, `/api/health`, and WebSocket cross-play.

#![allow(clippy::expect_used, clippy::panic, clippy::unwrap_used)]

use std::collections::BTreeSet;
use std::io::{BufRead, BufReader, Read, Write};
use std::net::{SocketAddr, TcpStream};
use std::path::PathBuf;
use std::process::{Child, Command, Stdio};
use std::thread;
use std::time::{Duration, Instant};

use sa_contracts::{Bundle, Terms};
use sa_domain::{Money, PlayerId};
use sa_gameplay::{Content, GameCommand, Phase, PlayerView};
use sa_net_client::{Connection, ConnectionEvent};
use sa_protocol::{
    ClientMessage, Entry, MAX_CLIENT_FRAME, PROTOCOL_VERSION, RoomCommand, ServerMessage,
};
use sa_server::config::ServerConfig;
use sa_server::net::{self, WebEndpoint};
use sa_server::room::Room;
use sa_server::ws;

const PATIENCE: Duration = Duration::from_secs(5);

struct Addresses {
    tcp: SocketAddr,
    web: SocketAddr,
}

fn start_server(web_dir: Option<PathBuf>) -> Addresses {
    let config = ServerConfig {
        port: 0,
        web_port: Some(0),
        web_dir: web_dir.clone(),
        ..ServerConfig::default()
    };
    let (report, addresses) = std::sync::mpsc::channel();
    thread::spawn(move || {
        let entropy = Box::new(|| getrandom::u64().unwrap());
        let room = Room::new(config.clone(), Content::embedded().unwrap(), entropy);
        let runtime = tokio::runtime::Builder::new_current_thread()
            .enable_all()
            .build()
            .unwrap();
        runtime.block_on(async {
            let listener = net::bind(&config).await.unwrap();
            let web_listener = net::bind_port(config.bind, 0).await.unwrap();
            report
                .send(Addresses {
                    tcp: listener.local_addr().unwrap(),
                    web: web_listener.local_addr().unwrap(),
                })
                .unwrap();
            net::serve_with_web(
                listener,
                Some(WebEndpoint {
                    listener: web_listener,
                    dir: web_dir,
                }),
                None,
                room,
                std::future::pending(),
            )
            .await;
        });
    });
    addresses.recv_timeout(PATIENCE).unwrap()
}

struct WsClient {
    stream: TcpStream,
    buffered: Vec<u8>,
    seq: u64,
}

impl WsClient {
    fn connect(addr: SocketAddr) -> Self {
        let mut stream = TcpStream::connect(addr).unwrap();
        stream.set_read_timeout(Some(PATIENCE)).unwrap();
        stream.set_write_timeout(Some(PATIENCE)).unwrap();
        let key = "dGhlIHNhbXBsZSBub25jZQ==";
        let request = format!(
            "GET /ws HTTP/1.1\r\n\
             Host: {addr}\r\n\
             Upgrade: websocket\r\n\
             Connection: Upgrade\r\n\
             Sec-WebSocket-Key: {key}\r\n\
             Sec-WebSocket-Version: 13\r\n\r\n"
        );
        stream.write_all(request.as_bytes()).unwrap();
        stream.flush().unwrap();

        let mut raw = Vec::new();
        let mut chunk = [0u8; 512];
        let header_end = loop {
            let n = stream.read(&mut chunk).unwrap();
            assert!(n > 0, "closed before HTTP 101");
            raw.extend_from_slice(&chunk[..n]);
            if let Some(pos) = raw.windows(4).position(|w| w == b"\r\n\r\n") {
                break pos;
            }
        };
        let head = String::from_utf8(raw[..header_end].to_vec()).unwrap();
        assert!(head.starts_with("HTTP/1.1 101"), "unexpected head: {head}");
        let expected_accept = ws::accept_key(key);
        let has_accept = head.lines().any(|line| {
            line.split_once(':').is_some_and(|(name, value)| {
                name.eq_ignore_ascii_case("sec-websocket-accept") && value.trim() == expected_accept
            })
        });
        assert!(has_accept, "missing/invalid Sec-WebSocket-Accept: {head}");
        Self {
            stream,
            buffered: raw[header_end + 4..].to_vec(),
            seq: 0,
        }
    }

    fn send_raw_frame(&mut self, fin: bool, opcode: u8, payload: &[u8], masked: bool) {
        let mut frame = Vec::new();
        frame.push(if fin { 0x80 | opcode } else { opcode });
        let mask_bit = if masked { 0x80 } else { 0x00 };
        let len = payload.len();
        if len <= 125 {
            frame.push(mask_bit | len as u8);
        } else if len <= usize::from(u16::MAX) {
            frame.push(mask_bit | 126);
            frame.extend_from_slice(&(len as u16).to_be_bytes());
        } else {
            frame.push(mask_bit | 127);
            frame.extend_from_slice(&(len as u64).to_be_bytes());
        }
        if masked {
            let mask = [0x12, 0x34, 0x56, 0x78];
            frame.extend_from_slice(&mask);
            for (i, byte) in payload.iter().enumerate() {
                frame.push(byte ^ mask[i & 3]);
            }
        } else {
            frame.extend_from_slice(payload);
        }
        self.stream.write_all(&frame).unwrap();
        self.stream.flush().unwrap();
    }

    fn send_text(&mut self, text: &str) {
        self.send_raw_frame(true, 0x1, text.as_bytes(), true);
    }

    fn send_message(&mut self, message: &ClientMessage) {
        self.send_text(&serde_json::to_string(message).unwrap());
    }

    fn hello(&mut self, protocol: u32, entry: Entry) {
        self.send_message(&ClientMessage::Hello { protocol, entry });
    }

    fn send_command(&mut self, command: RoomCommand) {
        self.seq += 1;
        self.send_message(&ClientMessage::Command {
            seq: self.seq,
            command,
        });
    }

    fn read_exact(&mut self, count: usize) -> Option<Vec<u8>> {
        while self.buffered.len() < count {
            let mut chunk = [0u8; 4096];
            match self.stream.read(&mut chunk) {
                Ok(0) | Err(_) => return None,
                Ok(n) => self.buffered.extend_from_slice(&chunk[..n]),
            }
        }
        Some(self.buffered.drain(..count).collect())
    }

    /// Returns `(opcode, payload)`.
    fn read_frame(&mut self) -> Option<(u8, Vec<u8>)> {
        let head = self.read_exact(2)?;
        let opcode = head[0] & 0x0F;
        let masked = (head[1] & 0x80) != 0;
        assert!(!masked, "server must not mask frames");
        let len7 = head[1] & 0x7F;
        let len = match len7 {
            0..=125 => usize::from(len7),
            126 => {
                let b = self.read_exact(2)?;
                usize::from(u16::from_be_bytes([b[0], b[1]]))
            }
            _ => {
                let b = self.read_exact(8)?;
                usize::try_from(u64::from_be_bytes([
                    b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7],
                ]))
                .unwrap()
            }
        };
        let payload = self.read_exact(len)?;
        Some((opcode, payload))
    }

    fn read_message(&mut self) -> Option<ServerMessage> {
        loop {
            let (opcode, payload) = self.read_frame()?;
            match opcode {
                0x1 => return Some(serde_json::from_slice(&payload).unwrap()),
                0x8 => return None,
                0x9 | 0xA => continue,
                other => panic!("unexpected opcode {other}"),
            }
        }
    }

    fn wait_for<T>(&mut self, pick: impl Fn(&ServerMessage) -> Option<T>) -> T {
        let deadline = Instant::now() + PATIENCE;
        while Instant::now() < deadline {
            let message = self.read_message().expect("websocket closed early");
            if let Some(found) = pick(&message) {
                return found;
            }
        }
        panic!("nothing arrived on websocket in time");
    }

    fn wait_farewell(&mut self) -> String {
        let deadline = Instant::now() + PATIENCE;
        while Instant::now() < deadline {
            match self.read_message().expect("expected closing message") {
                ServerMessage::Closing { code, .. } => return code,
                _ => continue,
            }
        }
        panic!("expected Closing before timeout");
    }
}

fn tcp_join(address: SocketAddr, name: &str) -> Connection {
    Connection::open(
        address.to_string(),
        Entry::Join {
            name: name.into(),
            password: None,
            host_token: None,
            character: None,
        },
    )
}

fn tcp_wait_for<T>(client: &mut Connection, pick: impl Fn(&ServerMessage) -> Option<T>) -> T {
    let deadline = Instant::now() + PATIENCE;
    while let Some(event) = client.wait(deadline.saturating_duration_since(Instant::now())) {
        match event {
            ConnectionEvent::Message(message) => {
                if let Some(found) = pick(&message) {
                    return found;
                }
            }
            ConnectionEvent::Closed(cause) => panic!("tcp closed: {cause:?}"),
        }
    }
    panic!("nothing arrived on tcp in time");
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

fn ws_join(addr: SocketAddr, name: &str) -> (WsClient, String) {
    let mut client = WsClient::connect(addr);
    client.hello(
        PROTOCOL_VERSION,
        Entry::Join {
            name: name.into(),
            password: None,
            host_token: None,
            character: None,
        },
    );
    let token = client.wait_for(token_in);
    (client, token)
}

fn http_request(addr: SocketAddr, raw: &str) -> (String, Vec<u8>) {
    let mut stream = TcpStream::connect(addr).unwrap();
    stream.set_read_timeout(Some(PATIENCE)).unwrap();
    stream.write_all(raw.as_bytes()).unwrap();
    stream.flush().unwrap();
    let mut bytes = Vec::new();
    stream.read_to_end(&mut bytes).unwrap();
    let pos = bytes
        .windows(4)
        .position(|w| w == b"\r\n\r\n")
        .expect("missing HTTP header terminator");
    let head = String::from_utf8(bytes[..pos].to_vec()).unwrap();
    let body = bytes[pos + 4..].to_vec();
    (head, body)
}

fn choose_turn_command(view: &PlayerView) -> Option<GameCommand> {
    match view.phase {
        Phase::AwaitingRoll | Phase::AwaitingFare { .. } => Some(GameCommand::RollDice),
        Phase::AwaitingPurchase { property }
            if view.my_cash >= view.properties[property.index()].quote =>
        {
            Some(GameCommand::BuyProperty)
        }
        Phase::AwaitingPurchase { .. } => Some(GameCommand::DeclinePurchase),
        Phase::AwaitingEndTurn => Some(GameCommand::EndTurn),
        Phase::AwaitingDiscard => Some(GameCommand::DiscardCard {
            card: view.my_cards[0].id,
        }),
        Phase::AwaitingPayment { .. } | Phase::Finished { .. } => None,
    }
}

#[test]
fn cross_play_tcp_host_and_websocket_guest_play_in_sync() {
    let addrs = start_server(None);
    let mut ana = tcp_join(addrs.tcp, "Ana");
    tcp_wait_for(&mut ana, token_in);
    let (mut bia, _token) = ws_join(addrs.web, "Bia");

    bia.send_command(RoomCommand::SetReady { ready: true });
    tcp_wait_for(&mut ana, |message| match message {
        ServerMessage::RoomChanged { room } => room.members.get(1)?.ready.then_some(()),
        _ => None,
    });
    ana.send(RoomCommand::StartMatch);

    let mut ana_view = tcp_wait_for(&mut ana, view_in);
    let mut bia_view = bia.wait_for(view_in);
    let mut bought_by_bia = None;
    let mut bought_by_ana = None;

    for _ in 0..40 {
        let titles = |view: &PlayerView| -> Vec<_> {
            view.properties
                .iter()
                .map(|it| (it.owner, it.quote, it.rent))
                .collect()
        };
        assert_eq!(ana_view.turn, bia_view.turn);
        assert_eq!(titles(&ana_view), titles(&bia_view));
        assert_eq!(ana_view.players, bia_view.players);

        if bought_by_ana.is_none() {
            bought_by_ana = ana_view
                .properties
                .iter()
                .enumerate()
                .find_map(|(i, p)| (p.owner == Some(PlayerId(0))).then_some(i as u8));
        }
        if bought_by_bia.is_none() {
            bought_by_bia = bia_view
                .properties
                .iter()
                .enumerate()
                .find_map(|(i, p)| (p.owner == Some(PlayerId(1))).then_some(i as u8));
        }
        if bought_by_ana.is_some() && bought_by_bia.is_some() {
            break;
        }

        let active = ana_view.turn;
        let current = if active == PlayerId(0) {
            &ana_view
        } else {
            &bia_view
        };
        let Some(command) = choose_turn_command(current) else {
            break;
        };
        if active == PlayerId(0) {
            ana.send(RoomCommand::Play {
                command: Box::new(command),
            });
        } else {
            bia.send_command(RoomCommand::Play {
                command: Box::new(command),
            });
        }
        ana_view = tcp_wait_for(&mut ana, view_in);
        bia_view = bia.wait_for(view_in);
    }

    assert!(
        bought_by_ana.is_some() || bought_by_bia.is_some(),
        "expected at least one property purchase"
    );

    // Execute a cross-transport offer + accept between TCP host and WS guest.
    if let Some(prop) = bought_by_ana {
        let offer = GameCommand::PublishOffer {
            owner: PlayerId(0),
            terms: Terms {
                gives: Bundle {
                    cash: Money::from_cents(100_000).unwrap(),
                    ..Bundle::default()
                },
                receives: Bundle {
                    properties: BTreeSet::from([sa_domain::PropertyId(prop)]),
                    ..Bundle::default()
                },
            },
        };
        bia.send_command(RoomCommand::Play {
            command: Box::new(offer),
        });
        let ana_after = tcp_wait_for(&mut ana, view_in);
        let neg = ana_after
            .negotiations
            .first()
            .expect("negotiation should be visible to TCP host");
        let version = neg.offers[0].version;
        ana.send(RoomCommand::Play {
            command: Box::new(GameCommand::AcceptOffer {
                negotiation: neg.id,
                version,
            }),
        });
    } else if let Some(prop) = bought_by_bia {
        let offer = GameCommand::PublishOffer {
            owner: PlayerId(1),
            terms: Terms {
                gives: Bundle {
                    cash: Money::from_cents(100_000).unwrap(),
                    ..Bundle::default()
                },
                receives: Bundle {
                    properties: BTreeSet::from([sa_domain::PropertyId(prop)]),
                    ..Bundle::default()
                },
            },
        };
        ana.send(RoomCommand::Play {
            command: Box::new(offer),
        });
        let bia_after = bia.wait_for(view_in);
        let neg = bia_after
            .negotiations
            .first()
            .expect("negotiation should be visible to WS guest");
        let version = neg.offers[0].version;
        bia.send_command(RoomCommand::Play {
            command: Box::new(GameCommand::AcceptOffer {
                negotiation: neg.id,
                version,
            }),
        });
    }
    let ana_final = tcp_wait_for(&mut ana, view_in);
    let bia_final = bia.wait_for(view_in);
    assert_eq!(ana_final.negotiations.len(), bia_final.negotiations.len());
    assert!(!ana_final.negotiations.is_empty());
}

#[test]
fn websocket_client_resumes_after_drop() {
    let addrs = start_server(None);
    let mut ana = tcp_join(addrs.tcp, "Ana");
    tcp_wait_for(&mut ana, token_in);
    let (mut bia, token) = ws_join(addrs.web, "Bia");

    bia.send_command(RoomCommand::SetReady { ready: true });
    tcp_wait_for(&mut ana, |message| match message {
        ServerMessage::RoomChanged { room } => room.members.get(1)?.ready.then_some(()),
        _ => None,
    });
    ana.send(RoomCommand::StartMatch);
    bia.wait_for(view_in);
    drop(bia);

    let pause = tcp_wait_for(&mut ana, |message| match message {
        ServerMessage::RoomChanged { room } => room.pause.clone(),
        _ => None,
    });
    assert_eq!(pause.waiting_for, PlayerId(1));

    let mut resumed = WsClient::connect(addrs.web);
    resumed.hello(
        PROTOCOL_VERSION,
        Entry::Resume {
            session_token: token,
        },
    );
    let me = resumed.wait_for(|message| match message {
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
fn websocket_hostile_and_protocol_errors_are_refused() {
    let addrs = start_server(None);

    // Incompatible protocol.
    let mut bad_proto = WsClient::connect(addrs.web);
    bad_proto.hello(
        999,
        Entry::Join {
            name: "Eva".into(),
            password: None,
            host_token: None,
            character: None,
        },
    );
    assert_eq!(bad_proto.wait_farewell(), "incompatible_protocol");

    // Unmasked frame.
    let mut unmasked = WsClient::connect(addrs.web);
    unmasked.send_raw_frame(true, 0x1, br#"{"type":"ping"}"#, false);
    assert_eq!(unmasked.wait_farewell(), "malformed_message");

    // Binary frame.
    let mut binary = WsClient::connect(addrs.web);
    binary.send_raw_frame(true, 0x2, b"bin", true);
    assert_eq!(binary.wait_farewell(), "malformed_message");

    // Malformed JSON.
    let mut bad_json = WsClient::connect(addrs.web);
    bad_json.send_text("{nao eh json");
    assert_eq!(bad_json.wait_farewell(), "malformed_message");

    // Oversized message.
    let mut huge = WsClient::connect(addrs.web);
    let big = vec![b'a'; MAX_CLIENT_FRAME + 10];
    huge.send_raw_frame(true, 0x1, &big, true);
    assert_eq!(huge.wait_farewell(), "malformed_message");

    // Rate limit flood.
    let (mut flood, _) = ws_join(addrs.web, "Rui");
    for _ in 0..120 {
        flood.send_message(&ClientMessage::Ping);
    }
    assert_eq!(flood.wait_farewell(), "rate_limited");

    // Protocol Ping and RFC 6455 Ping/Pong both work cleanly.
    let (mut ok, _) = ws_join(addrs.web, "Lia");
    ok.send_raw_frame(true, 0x9, b"ping!", true);
    let payload = loop {
        let (opcode, payload) = ok.read_frame().expect("expected RFC pong");
        if opcode == 0xA {
            break payload;
        }
        assert_eq!(opcode, 0x1, "unexpected opcode {opcode}");
    };
    assert_eq!(payload, b"ping!");
    ok.send_message(&ClientMessage::Ping);
    ok.wait_for(|message| matches!(message, ServerMessage::Pong).then_some(()));
}

#[test]
fn http_serves_static_files_health_and_blocks_traversal() {
    let dir = std::env::temp_dir().join(format!(
        "sa_web_test_{}_{}",
        std::process::id(),
        getrandom::u64().unwrap()
    ));
    std::fs::create_dir_all(dir.join("art")).unwrap();
    std::fs::write(dir.join("index.html"), b"<h1>Santo Andre</h1>").unwrap();
    std::fs::write(dir.join("art").join("face.png"), b"PNGDATA").unwrap();
    std::fs::write(dir.join("secret.txt"), b"segredo").unwrap();

    let addrs = start_server(Some(dir.clone()));

    let (head, body) = http_request(
        addrs.web,
        "GET /api/health HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n",
    );
    assert!(head.starts_with("HTTP/1.1 200 OK"), "{head}");
    let health: serde_json::Value = serde_json::from_slice(&body).unwrap();
    assert_eq!(health["ok"], true);
    assert_eq!(health["protocol"], PROTOCOL_VERSION);

    let (head, body) = http_request(
        addrs.web,
        "HEAD /api/health HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n",
    );
    assert!(head.starts_with("HTTP/1.1 200 OK"), "{head}");
    assert!(body.is_empty());

    for target in ["/", "/?v=1"] {
        let (head, body) = http_request(
            addrs.web,
            &format!("GET {target} HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n"),
        );
        assert!(head.starts_with("HTTP/1.1 200 OK"), "{head}");
        assert!(head.contains("no-cache"), "{head}");
        assert_eq!(body, b"<h1>Santo Andre</h1>");
    }

    let (head, body) = http_request(
        addrs.web,
        "GET /art/face.png HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n",
    );
    assert!(head.starts_with("HTTP/1.1 200 OK"), "{head}");
    assert!(head.contains("image/png"), "{head}");
    assert!(head.contains("max-age=86400"), "{head}");
    assert_eq!(body, b"PNGDATA");

    for bad in ["/../Cargo.toml", "/%2e%2e/Cargo.toml", "/secret.txt"] {
        let (head, _) = http_request(
            addrs.web,
            &format!("GET {bad} HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n"),
        );
        assert!(head.starts_with("HTTP/1.1 404"), "{bad}: {head}");
    }

    let _ = std::fs::remove_dir_all(&dir);
}

#[test]
fn http_serves_real_web_pwa_directory() {
    let web_dir = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../web");
    assert!(web_dir.is_dir(), "missing web/ directory");
    let addrs = start_server(Some(web_dir));
    let checks = [
        ("/", "text/html"),
        ("/manifest.webmanifest", "application/manifest+json"),
        ("/sw.js", "application/javascript"),
        ("/css/tokens.css", "text/css"),
        ("/js/main.js", "application/javascript"),
        ("/data/messages.json", "application/json"),
        ("/art/cast/ze/calm.webp", "image/webp"),
        ("/icons/icon-192.png", "image/png"),
    ];
    for (path, expected_type) in checks {
        let (head, body) = http_request(
            addrs.web,
            &format!("GET {path} HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n"),
        );
        assert!(head.starts_with("HTTP/1.1 200 OK"), "{path}: {head}");
        assert!(head.contains(expected_type), "{path}: {head}");
        assert!(!body.is_empty(), "{path} body was empty");
    }
}

#[test]
fn http_serves_packed_web_archive() {
    let entries: &[(&str, &[u8])] = &[
        ("art/face.webp", b"WEBPDATA"),
        ("index.html", b"<h1>Packed</h1>"),
        ("js/main.js", b"console.log(1);"),
        ("manifest.webmanifest", b"{}"),
    ];
    let mut pack = Vec::new();
    pack.extend_from_slice(b"SAWEB001");
    pack.extend_from_slice(&(entries.len() as u32).to_be_bytes());
    for (rel, data) in entries {
        pack.extend_from_slice(&(rel.len() as u16).to_be_bytes());
        pack.extend_from_slice(rel.as_bytes());
        pack.extend_from_slice(&(data.len() as u32).to_be_bytes());
        pack.extend_from_slice(data);
    }
    let pak_path = std::env::temp_dir().join(format!(
        "sa_web_pack_{}_{}.pak",
        std::process::id(),
        getrandom::u64().unwrap()
    ));
    std::fs::write(&pak_path, &pack).unwrap();

    let addrs = start_server(Some(pak_path.clone()));
    let checks = [
        ("/", "text/html", "no-cache", &b"<h1>Packed</h1>"[..]),
        (
            "/js/main.js",
            "application/javascript",
            "no-cache",
            &b"console.log(1);"[..],
        ),
        (
            "/art/face.webp",
            "image/webp",
            "max-age=86400",
            &b"WEBPDATA"[..],
        ),
        (
            "/manifest.webmanifest",
            "application/manifest+json",
            "no-cache",
            &b"{}"[..],
        ),
    ];
    for (path, expected_type, expected_cache, expected_body) in checks {
        let (head, body) = http_request(
            addrs.web,
            &format!("GET {path} HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n"),
        );
        assert!(head.starts_with("HTTP/1.1 200 OK"), "{path}: {head}");
        assert!(head.contains(expected_type), "{path}: {head}");
        assert!(head.contains(expected_cache), "{path}: {head}");
        assert_eq!(body.as_slice(), expected_body, "{path}");
    }
    for bad in ["/../Cargo.toml", "/missing.html"] {
        let (head, _) = http_request(
            addrs.web,
            &format!("GET {bad} HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n"),
        );
        assert!(head.starts_with("HTTP/1.1 404"), "{bad}: {head}");
    }
    let _ = std::fs::remove_file(&pak_path);
}

#[test]
fn managed_process_with_web_port_announces_and_shuts_down_cleanly() {
    let mut process: Child = Command::new(env!("CARGO_BIN_EXE_santo-andre-server"))
        .arg("--managed")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .unwrap();
    writeln!(
        process.stdin.as_mut().unwrap(),
        r#"{{"port":0,"web_port":0,"room_name":"Sala Web"}}"#
    )
    .unwrap();
    let mut line = String::new();
    BufReader::new(process.stdout.take().unwrap())
        .read_line(&mut line)
        .unwrap();
    let ready: serde_json::Value = serde_json::from_str(&line).unwrap();
    assert_eq!(ready["event"], "listening");
    let _tcp: SocketAddr = ready["address"].as_str().unwrap().parse().unwrap();
    let web: SocketAddr = ready["web_address"].as_str().unwrap().parse().unwrap();

    let (mut client, _) = ws_join(web, "Ana");
    drop(process.stdin.take());
    assert_eq!(client.wait_farewell(), "room_closed");

    let deadline = Instant::now() + PATIENCE;
    let status = loop {
        if let Some(status) = process.try_wait().unwrap() {
            break status;
        }
        assert!(Instant::now() < deadline, "server did not exit cleanly");
        thread::sleep(Duration::from_millis(20));
    };
    assert_eq!(status.code(), Some(0));
}

/// Asks for a WebSocket with extra headers and returns the first line of the answer.
fn knock(addr: SocketAddr, extra: &str) -> (TcpStream, String) {
    let mut stream = TcpStream::connect(addr).unwrap();
    stream.set_read_timeout(Some(PATIENCE * 2)).unwrap();
    let request = format!(
        "GET /ws HTTP/1.1\r\nHost: {addr}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n\
         Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\nSec-WebSocket-Version: 13\r\n{extra}\r\n"
    );
    stream.write_all(request.as_bytes()).unwrap();
    let mut answer = [0u8; 512];
    let count = stream.read(&mut answer).unwrap();
    let text = String::from_utf8_lossy(&answer[..count]);
    let first = text.lines().next().unwrap_or_default().to_owned();
    (stream, first)
}

#[test]
fn another_site_cannot_use_the_room() {
    let web = start_server(None).web;
    for (origin, expected) in [
        (format!("http://{web}"), "101"),
        ("https://outro.example".into(), "403"),
        ("null".into(), "403"),
    ] {
        let (_, answer) = knock(web, &format!("Origin: {origin}\r\n"));
        assert!(answer.contains(expected), "{origin}: {answer}");
    }
}

#[test]
fn pages_only_talk_to_the_room() {
    let web = start_server(None).web;
    let ask = |host: &str| {
        let request = format!("GET /api/health HTTP/1.1\r\nHost: {host}\r\n\r\n");
        http_request(web, &request).0
    };
    let head = ask("sala.trycloudflare.com");
    assert!(head.contains("wss://sala.trycloudflare.com;"), "{head}");
    assert!(head.contains("frame-ancestors 'none'"), "{head}");
    // What an address cannot have does not come back in the answer.
    let head = ask("x; script-src *");
    assert!(!head.contains("script-src *"), "{head}");
}

#[test]
fn strangers_wait_without_blocking_the_others() {
    let web = start_server(None).web;
    let from = |ip: &str| knock(web, &format!("CF-Connecting-IP: {ip}\r\n"));
    let mut crowd: Vec<_> = (0..8).map(|_| from("203.0.113.9")).collect();
    assert!(crowd.iter().all(|(_, answer)| answer.contains("101")));
    assert!(from("203.0.113.9").1.contains("503"));
    let friend = from("203.0.113.10");
    assert!(friend.1.contains("101"), "{}", friend.1);
    crowd.push(friend);
}

#[test]
fn a_slow_request_does_not_hold_its_place() {
    let web = start_server(None).web;
    let mut stream = TcpStream::connect(web).unwrap();
    stream.write_all(b"GET / HTTP/1.1\r\nX: ").unwrap();
    let started = Instant::now();
    // Each byte comes well before the limit. The whole does not.
    while started.elapsed() < Duration::from_secs(9) {
        thread::sleep(Duration::from_millis(500));
        if stream.write_all(b"a").is_err() {
            break;
        }
    }
    assert!(started.elapsed() < Duration::from_secs(8), "still open");
}

#[test]
fn control_frames_count_as_messages() {
    let web = start_server(None).web;
    let (mut flood, _) = ws_join(web, "Rui");
    for _ in 0..60 {
        flood.send_raw_frame(true, 0x9, b"", true);
    }
    assert_eq!(flood.wait_farewell(), "rate_limited");
}
