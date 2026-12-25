//! Looks for rooms in every network of this computer.

use std::io;
use std::net::{IpAddr, Ipv4Addr, SocketAddr, ToSocketAddrs, UdpSocket};
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc::{self, Receiver};
use std::thread::{self, JoinHandle};
use std::time::{Duration, Instant};

use sa_protocol::{DISCOVERY_PORT, FoundRoom, MAX_DATAGRAM, RoomAnnouncement, RoomQuery};

const SEARCH_TIME: Duration = Duration::from_millis(1_500);
/// Datagrams get lost, so the question is repeated.
const REPEAT_EVERY: Duration = Duration::from_millis(500);
const MAX_ROOMS: usize = 32;

/// Asks from the first address, which chooses the network, to the second.
pub type Route = (Ipv4Addr, SocketAddr);

/// A search on a background thread. Dropping it stops the thread and waits for it: the game
/// unloads this code when it closes, and nothing may still be running it.
#[derive(Debug)]
pub struct Search {
    result: Receiver<Vec<FoundRoom>>,
    cancelled: Arc<AtomicBool>,
    thread: Option<JoinHandle<()>>,
}

impl Search {
    /// Asks this computer and every network it is part of, virtual ones included.
    #[must_use]
    pub fn start() -> Self {
        Self::along(local_routes, SEARCH_TIME)
    }

    /// Asks along known routes. [`Search::start`] finds them by itself.
    #[must_use]
    pub fn along(routes: impl FnOnce() -> Vec<Route> + Send + 'static, time: Duration) -> Self {
        let (report, result) = mpsc::channel();
        let cancelled = Arc::new(AtomicBool::new(false));
        let flag = Arc::clone(&cancelled);
        let thread = thread::spawn(move || {
            // The owner may already be gone, which is fine.
            let _ = report.send(search(&routes(), time, &flag));
        });
        Self {
            result,
            cancelled,
            thread: Some(thread),
        }
    }

    /// The rooms found, once, when the search ends.
    pub fn poll(&mut self) -> Option<Vec<FoundRoom>> {
        self.result.try_recv().ok()
    }

    /// Waits for the end of the search. Meant for tests and headless tools.
    #[must_use]
    pub fn wait(self) -> Vec<FoundRoom> {
        self.result.recv().unwrap_or_default()
    }
}

impl Drop for Search {
    fn drop(&mut self) {
        self.cancelled.store(true, Ordering::Relaxed);
        if let Some(thread) = self.thread.take() {
            let _ = thread.join();
        }
    }
}

/// A broadcast leaves only through the network of the socket that sends it, so each local
/// address needs its own.
fn local_routes() -> Vec<Route> {
    let everyone = SocketAddr::from((Ipv4Addr::BROADCAST, DISCOVERY_PORT));
    let this_computer = SocketAddr::from((Ipv4Addr::LOCALHOST, DISCOVERY_PORT));
    let name = std::env::var("COMPUTERNAME").unwrap_or_default();
    let mut addresses: Vec<Ipv4Addr> = (name.as_str(), 0)
        .to_socket_addrs()
        .into_iter()
        .flatten()
        .filter_map(|address| match address.ip() {
            IpAddr::V4(ip) if !ip.is_loopback() => Some(ip),
            _ => None,
        })
        .collect();
    if addresses.is_empty() {
        addresses.push(Ipv4Addr::UNSPECIFIED);
    }
    addresses
        .into_iter()
        .map(|address| (address, everyone))
        .chain([(Ipv4Addr::LOCALHOST, this_computer)])
        .collect()
}

fn search(routes: &[Route], time: Duration, cancelled: &AtomicBool) -> Vec<FoundRoom> {
    // A network that refuses to work does not spoil the others.
    let sockets: Vec<(UdpSocket, SocketAddr)> = routes
        .iter()
        .filter_map(|&(from, to)| Some((open(from).ok()?, to)))
        .collect();
    let mut rooms: Vec<FoundRoom> = Vec::new();
    let started = Instant::now();
    let mut asked = 0;
    while started.elapsed() < time && !sockets.is_empty() && !cancelled.load(Ordering::Relaxed) {
        if started.elapsed() >= REPEAT_EVERY * asked {
            asked += 1;
            for (socket, to) in &sockets {
                let _ = socket.send_to(&RoomQuery::datagram(), to);
            }
        }
        for (socket, _) in &sockets {
            while let Some(room) = receive(socket) {
                let is_new = rooms.iter().all(|known| known.address != room.address);
                if is_new && rooms.len() < MAX_ROOMS {
                    rooms.push(room);
                }
            }
        }
        thread::sleep(Duration::from_millis(20));
    }
    rooms
}

fn open(from: Ipv4Addr) -> io::Result<UdpSocket> {
    let socket = UdpSocket::bind((from, 0))?;
    socket.set_broadcast(true)?;
    socket.set_nonblocking(true)?;
    Ok(socket)
}

/// Next valid answer already waiting in the socket.
fn receive(socket: &UdpSocket) -> Option<FoundRoom> {
    let mut buffer = [0; MAX_DATAGRAM + 1];
    // Bounded, so that a flood of rubbish cannot hold the search.
    for _ in 0..MAX_ROOMS {
        match socket.recv_from(&mut buffer) {
            Ok((length, peer)) => {
                let room = RoomAnnouncement::parse(&buffer[..length], peer.ip());
                if room.is_some() {
                    return room;
                }
            }
            Err(error) if error.kind() == io::ErrorKind::WouldBlock => return None,
            // Windows reports here that nobody listens at an address asked before.
            Err(_) => {}
        }
    }
    None
}
