//! Discovery over real sockets, only on this machine's loopback.

#![allow(clippy::expect_used, clippy::panic, clippy::unwrap_used)]

use std::net::{Ipv4Addr, SocketAddr, UdpSocket};
use std::thread;
use std::time::{Duration, Instant};

use sa_gameplay::Content;
use sa_net_client::Search;
use sa_protocol::{MAX_DATAGRAM, RoomQuery};
use sa_server::config::ServerConfig;
use sa_server::discovery::Beacon;
use sa_server::net;
use sa_server::room::Room;

const HERE: Ipv4Addr = Ipv4Addr::LOCALHOST;
const SHORT: Duration = Duration::from_millis(400);

/// Starts a room and returns its address and the one that answers questions.
fn start_server(password: Option<&str>) -> (SocketAddr, SocketAddr) {
    let config = ServerConfig {
        port: 0,
        room_name: "Sala da Ana".into(),
        password: password.map(Into::into),
        ..ServerConfig::default()
    };
    let (report, addresses) = std::sync::mpsc::channel();
    thread::spawn(move || {
        let room = Room::new(config.clone(), Content::embedded().unwrap(), Box::new(|| 7));
        let runtime = tokio::runtime::Builder::new_current_thread()
            .enable_all()
            .build()
            .unwrap();
        runtime.block_on(async {
            let listener = net::bind(&config).await.unwrap();
            let beacon = Beacon::bind(config.bind, 0).await;
            let discovery = beacon.as_ref().unwrap().local_addr().unwrap();
            report
                .send((listener.local_addr().unwrap(), discovery))
                .unwrap();
            net::serve(listener, beacon, room, std::future::pending()).await;
        });
    });
    addresses.recv_timeout(Duration::from_secs(5)).unwrap()
}

#[test]
fn a_room_is_found_with_its_real_address_and_no_secret() {
    let (address, discovery) = start_server(Some("abacaxi"));
    let rooms = Search::along(move || vec![(HERE, discovery), (HERE, discovery)], SHORT).wait();
    assert_eq!(rooms.len(), 1, "two routes to the same room are one room");
    let room = &rooms[0];
    assert_eq!(room.address, address.to_string());
    assert_eq!(
        (room.name.as_str(), room.players, room.max_players),
        ("Sala da Ana", 0, 6)
    );
    assert!(room.has_password && !room.in_match && room.compatible);
    assert!(!format!("{room:?}").contains("abacaxi"));
}

#[test]
fn a_broadcast_reaches_a_room_that_listens_at_a_single_address() {
    let (_, discovery) = start_server(None);
    let everyone = SocketAddr::from((Ipv4Addr::new(127, 255, 255, 255), discovery.port()));
    let rooms = Search::along(move || vec![(HERE, everyone)], SHORT).wait();
    assert_eq!(rooms.len(), 1);
}

#[test]
fn rubbish_gets_no_answer_and_the_rest_is_limited() {
    let (_, discovery) = start_server(None);
    let socket = UdpSocket::bind((HERE, 0)).unwrap();
    socket.set_read_timeout(Some(SHORT)).unwrap();
    let mut buffer = [0; 2 * MAX_DATAGRAM];
    let huge = [RoomQuery::datagram(), vec![b' '; 2_000]].concat();
    for rubbish in [b"oi".to_vec(), Vec::new(), huge] {
        socket.send_to(&rubbish, discovery).unwrap();
    }
    assert!(socket.recv_from(&mut buffer).is_err());

    for _ in 0..200 {
        socket.send_to(&RoomQuery::datagram(), discovery).unwrap();
    }
    let answers = std::iter::from_fn(|| socket.recv_from(&mut buffer).ok()).count();
    assert!((1..=40).contains(&answers), "{answers} answers");
}

#[test]
fn a_busy_port_only_turns_discovery_off() {
    let occupied = UdpSocket::bind((HERE, 0)).unwrap();
    let port = occupied.local_addr().unwrap().port();
    let runtime = tokio::runtime::Builder::new_current_thread()
        .enable_all()
        .build()
        .unwrap();
    let beacon = runtime.block_on(Beacon::bind(HERE.into(), port));
    assert!(beacon.is_none());
}

#[test]
fn giving_up_a_search_does_not_leave_it_running() {
    let started = Instant::now();
    drop(Search::along(Vec::new, Duration::from_secs(60)));
    drop(Search::along(
        || vec![(HERE, (HERE, 9).into())],
        Duration::from_secs(60),
    ));
    assert!(started.elapsed() < Duration::from_secs(5));
}
