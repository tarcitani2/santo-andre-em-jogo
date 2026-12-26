//! One connection to a server, on background threads. The owner polls [`Connection::poll`]
//! from its own loop, so nothing here ever blocks a frame.

mod discovery;

use std::io::{self, Read, Write};
use std::net::{Shutdown, TcpStream, ToSocketAddrs};
use std::sync::mpsc::{self, Receiver, RecvTimeoutError, Sender, TryRecvError};
use std::sync::{Arc, Mutex, PoisonError};
use std::thread;
use std::time::{Duration, Instant};

use sa_protocol::{
    ClientMessage, Entry, FrameDecoder, IDLE_TIMEOUT_MS, MAX_SERVER_FRAME, PING_INTERVAL_MS,
    PROTOCOL_VERSION, RoomCommand, ServerMessage, encode_frame,
};

pub use discovery::{Route, Search};

const CONNECT_TIMEOUT: Duration = Duration::from_secs(5);

#[derive(Clone, Debug, PartialEq)]
pub enum ConnectionEvent {
    Message(Box<ServerMessage>),
    /// Final event of a connection.
    Closed(CloseCause),
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum CloseCause {
    InvalidAddress,
    Unreachable,
    /// Established before, then ended by either side or by the network.
    Lost,
    /// The peer does not speak this protocol.
    Garbled,
}

impl CloseCause {
    #[must_use]
    pub const fn code(self) -> &'static str {
        match self {
            Self::InvalidAddress => "invalid_address",
            Self::Unreachable => "unreachable",
            Self::Lost => "connection_lost",
            Self::Garbled => "garbled_connection",
        }
    }
}

/// Dropping it closes the socket and ends the threads.
#[derive(Debug)]
pub struct Connection {
    outgoing: Sender<ClientMessage>,
    incoming: Receiver<ConnectionEvent>,
    socket: Arc<Mutex<SocketSlot>>,
    next_seq: u64,
}

#[derive(Debug, Default)]
struct SocketSlot {
    stream: Option<TcpStream>,
    cancelled: bool,
}

impl Connection {
    /// Starts connecting to `address` (`ip:port`) and asks for a seat.
    #[must_use]
    pub fn open(address: String, entry: Entry) -> Self {
        let (outgoing, to_send) = mpsc::channel();
        let (events, incoming) = mpsc::channel();
        let socket = Arc::new(Mutex::new(SocketSlot::default()));
        let slot = Arc::clone(&socket);
        thread::spawn(move || {
            let cause = run(&address, entry, to_send, &events, &slot);
            // The owner may already be gone, which is fine.
            let _ = events.send(ConnectionEvent::Closed(cause));
        });
        Self {
            outgoing,
            incoming,
            socket,
            next_seq: 1,
        }
    }

    /// Next event, if one is ready.
    pub fn poll(&mut self) -> Option<ConnectionEvent> {
        match self.incoming.try_recv() {
            Ok(event) => Some(self.observe(event)),
            Err(TryRecvError::Empty | TryRecvError::Disconnected) => None,
        }
    }

    /// Waits for the next event. Meant for tests and headless tools.
    pub fn wait(&mut self, timeout: Duration) -> Option<ConnectionEvent> {
        self.incoming
            .recv_timeout(timeout)
            .ok()
            .map(|event| self.observe(event))
    }

    /// Queues a command and returns its sequence number.
    pub fn send(&mut self, command: RoomCommand) -> u64 {
        let seq = self.next_seq;
        self.next_seq += 1;
        // A closed connection reports itself through `Closed`.
        let _ = self.outgoing.send(ClientMessage::Command { seq, command });
        seq
    }

    fn observe(&mut self, event: ConnectionEvent) -> ConnectionEvent {
        if let ConnectionEvent::Message(message) = &event
            && let ServerMessage::Welcome { last_seq, .. } = message.as_ref()
        {
            self.next_seq = self.next_seq.max(last_seq + 1);
        }
        event
    }
}

impl Connection {
    /// Says goodbye and closes. Whoever joins the thread waits at most `patience` for the server to
    /// hear it.
    pub fn leave(mut self, patience: Duration) -> thread::JoinHandle<()> {
        self.send(RoomCommand::Leave);
        thread::spawn(move || {
            let limit = Instant::now() + patience;
            loop {
                let left = limit.saturating_duration_since(Instant::now());
                match self.incoming.recv_timeout(left) {
                    Ok(ConnectionEvent::Closed(_)) | Err(_) => return,
                    Ok(_) => {}
                }
            }
        })
    }
}

impl Drop for Connection {
    fn drop(&mut self) {
        let mut slot = self.socket.lock().unwrap_or_else(PoisonError::into_inner);
        slot.cancelled = true;
        if let Some(stream) = slot.stream.take() {
            let _ = stream.shutdown(Shutdown::Both);
        }
    }
}

fn run(
    address: &str,
    entry: Entry,
    to_send: Receiver<ClientMessage>,
    events: &Sender<ConnectionEvent>,
    slot: &Mutex<SocketSlot>,
) -> CloseCause {
    let Ok(mut targets) = address.to_socket_addrs() else {
        return CloseCause::InvalidAddress;
    };
    let Some(target) = targets.next() else {
        return CloseCause::InvalidAddress;
    };
    let Ok(stream) = TcpStream::connect_timeout(&target, CONNECT_TIMEOUT) else {
        return CloseCause::Unreachable;
    };
    let Ok(writer) = prepare(&stream, slot) else {
        return CloseCause::Lost;
    };
    thread::spawn(move || write_loop(writer, entry, &to_send));
    read_loop(stream, events)
}

fn prepare(stream: &TcpStream, slot: &Mutex<SocketSlot>) -> io::Result<TcpStream> {
    stream.set_nodelay(true)?;
    stream.set_read_timeout(Some(Duration::from_millis(IDLE_TIMEOUT_MS)))?;
    stream.set_write_timeout(Some(CONNECT_TIMEOUT))?;
    let mut slot = slot.lock().unwrap_or_else(PoisonError::into_inner);
    if slot.cancelled {
        return Err(io::ErrorKind::ConnectionAborted.into());
    }
    slot.stream = Some(stream.try_clone()?);
    stream.try_clone()
}

fn write_loop(mut stream: TcpStream, entry: Entry, to_send: &Receiver<ClientMessage>) {
    let mut message = ClientMessage::Hello {
        protocol: PROTOCOL_VERSION,
        entry,
    };
    loop {
        let sent = encode_frame(&message).is_ok_and(|frame| stream.write_all(&frame).is_ok());
        if !sent {
            break;
        }
        message = match to_send.recv_timeout(Duration::from_millis(PING_INTERVAL_MS)) {
            Ok(next) => next,
            Err(RecvTimeoutError::Timeout) => ClientMessage::Ping,
            Err(RecvTimeoutError::Disconnected) => break,
        };
    }
    let _ = stream.shutdown(Shutdown::Both);
}

fn read_loop(mut stream: TcpStream, events: &Sender<ConnectionEvent>) -> CloseCause {
    let mut decoder = FrameDecoder::new(MAX_SERVER_FRAME);
    let mut chunk = [0; 4096];
    loop {
        match stream.read(&mut chunk) {
            Ok(0) | Err(_) => return CloseCause::Lost,
            Ok(count) => decoder.push(&chunk[..count]),
        }
        loop {
            let payload = match decoder.next_frame() {
                Ok(Some(payload)) => payload,
                Ok(None) => break,
                Err(_) => return CloseCause::Garbled,
            };
            let Ok(message) = serde_json::from_slice(&payload) else {
                return CloseCause::Garbled;
            };
            if events
                .send(ConnectionEvent::Message(Box::new(message)))
                .is_err()
            {
                return CloseCause::Lost;
            }
        }
    }
}
