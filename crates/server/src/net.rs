//! Network edge: TCP and optional HTTP/WebSocket feed a single queue into the room.

use std::collections::HashMap;
use std::io;
use std::net::IpAddr;
use std::path::PathBuf;
use std::sync::Arc;
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::Duration;

use sa_protocol::{
    ClientMessage, Entry, FrameDecoder, IDLE_TIMEOUT_MS, MAX_CLIENT_FRAME, MAX_SERVER_FRAME,
    PROTOCOL_VERSION, RoomCommand, RoomError, ServerMessage, encode_frame,
};
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::tcp::{OwnedReadHalf, OwnedWriteHalf};
use tokio::net::{TcpListener, TcpStream};
use tokio::sync::{mpsc, watch};
use tokio::task::JoinSet;
use tokio::time::{Instant, sleep, sleep_until, timeout};

use crate::config::ServerConfig;
use crate::discovery::{Beacon, next_query};
use crate::door::{Door, Guest, Queue, Source};
use crate::room::{LinkId, Output, Room, WallMs};
use crate::web;

/// Connections that did not get a seat yet, in all and from the same place. Whoever has a seat
/// does not count: the room already limits them.
const MAX_GUESTS: usize = 64;
const MAX_GUESTS_EACH: usize = 8;
/// Messages waiting for one client. A client that falls further behind is disconnected.
pub(crate) const OUTBOX_MESSAGES: usize = 64;
const INBOX_MESSAGES: usize = 256;
pub(crate) const HELLO_TIMEOUT: Duration = Duration::from_secs(5);
pub(crate) const WRITE_TIMEOUT: Duration = Duration::from_secs(10);
pub(crate) const FAREWELL_TIMEOUT: Duration = Duration::from_secs(1);
pub(crate) const MESSAGES_PER_SECOND: f64 = 20.0;
pub(crate) const MESSAGE_BURST: f64 = 40.0;

type Frame = Vec<u8>;

/// Optional HTTP/WebSocket listener started alongside the TCP game listener.
pub struct WebEndpoint {
    pub listener: TcpListener,
    pub dir: Option<PathBuf>,
}

pub(crate) enum Outbox {
    Tcp(mpsc::Sender<Frame>),
    Ws(mpsc::Sender<Arc<str>>),
}

pub(crate) enum Inbound {
    Enter {
        link: LinkId,
        guest: Arc<Guest>,
        entry: Entry,
        outbox: Outbox,
    },
    Command {
        link: LinkId,
        seq: u64,
        command: RoomCommand,
    },
    Gone {
        link: LinkId,
    },
}

/// Binds the configured TCP port, or any free one when it is taken or reserved by Windows.
pub async fn bind(config: &ServerConfig) -> io::Result<TcpListener> {
    bind_port(config.bind, config.port).await
}

/// Binds a port on `bind`, falling back to any free port if unavailable.
pub async fn bind_port(bind: IpAddr, port: u16) -> io::Result<TcpListener> {
    match TcpListener::bind((bind, port)).await {
        Err(error)
            if matches!(
                error.kind(),
                io::ErrorKind::AddrInUse | io::ErrorKind::PermissionDenied
            ) =>
        {
            tracing::warn!(port, %error, "port unavailable, choosing another");
            TcpListener::bind((bind, 0)).await
        }
        result => result,
    }
}

/// Runs the room over TCP until the host closes it or `stop` completes.
pub async fn serve(
    listener: TcpListener,
    beacon: Option<Beacon>,
    room: Room,
    stop: impl Future<Output = ()>,
) {
    serve_with_web(listener, None, beacon, room, stop).await;
}

/// Runs the room over TCP and an optional HTTP/WebSocket listener until closed or `stop` completes.
pub async fn serve_with_web(
    listener: TcpListener,
    web: Option<WebEndpoint>,
    mut beacon: Option<Beacon>,
    mut room: Room,
    stop: impl Future<Output = ()>,
) {
    let started = Instant::now();
    let wall = || -> WallMs { u64::try_from(started.elapsed().as_millis()).unwrap_or(WallMs::MAX) };
    let (inbox_sender, mut inbox) = mpsc::channel(INBOX_MESSAGES);
    let mut links = Links::default();
    let mut connections = JoinSet::new();
    let next_link = Arc::new(AtomicU64::new(1));
    let guests = Queue::new(MAX_GUESTS, MAX_GUESTS_EACH);
    let port = listener.local_addr().map_or(0, |address| address.port());
    let (shutdown_tx, shutdown_rx) = watch::channel(false);
    let web_task = web.map(|endpoint| {
        tokio::spawn(web::accept_loop(
            endpoint,
            next_link.clone(),
            guests.clone(),
            inbox_sender.clone(),
            shutdown_rx,
        ))
    });
    tokio::pin!(stop);

    loop {
        let wake = room
            .next_deadline(wall())
            .map(|at| started + Duration::from_millis(at));
        tokio::select! {
            () = &mut stop => break,
            accepted = listener.accept() => match accepted {
                Ok((stream, peer)) => {
                    let local = stream.local_addr().map_or(peer.ip(), |it| it.ip());
                    let source = Source::of(peer.ip(), local, None);
                    let Some(guest) = Guest::arrive(&guests, source) else {
                        tracing::warn!("too many connections");
                        continue;
                    };
                    let link = LinkId(next_link.fetch_add(1, Ordering::Relaxed));
                    tracing::info!(link = link.0, "connection accepted");
                    connections.spawn(connection(stream, link, inbox_sender.clone(), guest));
                }
                Err(error) => {
                    tracing::warn!(%error, "accept failed");
                    sleep(Duration::from_millis(50)).await;
                }
            },
            Some(inbound) = inbox.recv() => links.dispatch(&mut room, inbound, wall()),
            () = sleep_until(wake.unwrap_or(started)), if wake.is_some() => room.tick(wall()),
            Some(_) = connections.join_next() => {}
            peer = next_query(&mut beacon) => {
                if let Some(beacon) = &beacon {
                    beacon.answer(peer, &room.announcement(port)).await;
                }
            }
        }
        if links.deliver(&mut room, wall()).is_break() {
            break;
        }
    }

    tracing::info!("closing the room");
    links.close_all(RoomError::RoomClosed);
    let _ = shutdown_tx.send(true);
    let farewell = async {
        while connections.join_next().await.is_some() {}
        if let Some(task) = web_task {
            let _ = task.await;
        }
    };
    let _ = timeout(FAREWELL_TIMEOUT * 2, farewell).await;
}

#[derive(Default)]
struct Links {
    open: HashMap<LinkId, Outbox>,
    door: Door,
}

impl Links {
    fn dispatch(&mut self, room: &mut Room, inbound: Inbound, now: WallMs) {
        self.door.follow(room);
        match inbound {
            Inbound::Enter {
                link,
                guest,
                entry,
                outbox,
            } => {
                self.open.insert(link, outbox);
                match self.door.enter(room, &guest, link, entry, now) {
                    Ok(player) => tracing::info!(link = link.0, player = player.0, "seated"),
                    Err(error) => {
                        tracing::info!(link = link.0, %error, "entry refused");
                        self.hang_up(link, Some(error));
                    }
                }
            }
            Inbound::Command { link, seq, command } => room.command(link, seq, command, now),
            Inbound::Gone { link } => {
                tracing::info!(link = link.0, "connection ended");
                self.open.remove(&link);
                room.disconnected(link, now);
            }
        }
    }

    fn deliver(&mut self, room: &mut Room, now: WallMs) -> std::ops::ControlFlow<()> {
        while let Some(output) = room.next_output() {
            match output {
                Output::Send(link, message) => {
                    if !self.send(link, &message) {
                        tracing::warn!(link = link.0, "client too slow, disconnecting");
                        self.open.remove(&link);
                        room.disconnected(link, now);
                    }
                }
                Output::Hangup(link, reason) => self.hang_up(link, reason),
                Output::Expelled(player) => self.door.expel(player, now),
                Output::Shutdown => return std::ops::ControlFlow::Break(()),
            }
        }
        std::ops::ControlFlow::Continue(())
    }

    /// Returns false when the client cannot keep up. Unknown links are already closing.
    fn send(&self, link: LinkId, message: &ServerMessage) -> bool {
        let Some(outbox) = self.open.get(&link) else {
            return true;
        };
        match outbox {
            Outbox::Tcp(sender) => match encode_frame(message) {
                Ok(frame) => sender.try_send(frame).is_ok(),
                Err(error) => {
                    tracing::error!(%error, "message not sent");
                    true
                }
            },
            Outbox::Ws(sender) => match serde_json::to_string(message) {
                Ok(json) if json.len() <= MAX_SERVER_FRAME => {
                    sender.try_send(Arc::from(json)).is_ok()
                }
                Ok(json) => {
                    tracing::error!(bytes = json.len(), "websocket message too large");
                    true
                }
                Err(error) => {
                    tracing::error!(%error, "websocket message not serialized");
                    true
                }
            },
        }
    }

    /// Dropping the outbox lets the connection flush what is queued and then close.
    fn hang_up(&mut self, link: LinkId, reason: Option<RoomError>) {
        if let Some(reason) = reason {
            self.send(link, &farewell(reason));
        }
        self.open.remove(&link);
    }

    fn close_all(&mut self, reason: RoomError) {
        for link in self.open.keys().copied().collect::<Vec<_>>() {
            self.hang_up(link, Some(reason));
        }
    }
}

pub(crate) fn farewell(reason: RoomError) -> ServerMessage {
    ServerMessage::Closing {
        code: reason.code().into(),
        server_protocol: PROTOCOL_VERSION,
    }
}

async fn connection(
    stream: TcpStream,
    link: LinkId,
    inbox: mpsc::Sender<Inbound>,
    guest: Arc<Guest>,
) {
    let _ = stream.set_nodelay(true);
    let (mut reader, mut writer) = stream.into_split();
    let (outbox, mut queued) = mpsc::channel(OUTBOX_MESSAGES);
    let violation = tokio::select! {
        result = read_loop(&mut reader, link, &guest, outbox, &inbox) => result.err(),
        () = write_loop(&mut writer, &mut queued) => None,
    };
    let _ = inbox.send(Inbound::Gone { link }).await;
    if let Some(error) = violation {
        tracing::warn!(link = link.0, %error, "connection refused");
        if let Ok(frame) = encode_frame(&farewell(error)) {
            let _ = timeout(WRITE_TIMEOUT, writer.write_all(&frame)).await;
        }
    }
    // Closing with unread bytes would reset the connection and could destroy the farewell.
    let _ = writer.shutdown().await;
    let _ = timeout(
        FAREWELL_TIMEOUT,
        tokio::io::copy(&mut reader, &mut tokio::io::sink()),
    )
    .await;
}

/// Ends with `Ok` when the client leaves and with an error when it breaks the protocol.
async fn read_loop(
    reader: &mut OwnedReadHalf,
    link: LinkId,
    guest: &Arc<Guest>,
    outbox: mpsc::Sender<Frame>,
    inbox: &mpsc::Sender<Inbound>,
) -> Result<(), RoomError> {
    let mut frames = FrameReader::new(reader);
    let Ok(first) = timeout(HELLO_TIMEOUT, frames.next()).await else {
        return Err(RoomError::MalformedMessage);
    };
    let entry = match first? {
        Some(ClientMessage::Hello {
            protocol: PROTOCOL_VERSION,
            entry,
        }) => entry,
        Some(ClientMessage::Hello { .. }) => return Err(RoomError::IncompatibleProtocol),
        Some(_) => return Err(RoomError::MalformedMessage),
        None => return Ok(()),
    };
    let pongs = outbox.downgrade();
    if inbox
        .send(Inbound::Enter {
            link,
            guest: Arc::clone(guest),
            entry,
            outbox: Outbox::Tcp(outbox),
        })
        .await
        .is_err()
    {
        return Ok(());
    }
    let pong = encode_frame(&ServerMessage::Pong).map_err(|_| RoomError::MalformedMessage)?;
    let mut allowance = Allowance::new(MESSAGES_PER_SECOND, MESSAGE_BURST);
    loop {
        // Silence and a clean exit look the same from here: the player is gone.
        let Ok(next) = timeout(Duration::from_millis(IDLE_TIMEOUT_MS), frames.next()).await else {
            return Ok(());
        };
        let Some(message) = next? else { return Ok(()) };
        if !allowance.take() {
            return Err(RoomError::RateLimited);
        }
        match message {
            ClientMessage::Command { seq, command } => {
                if inbox
                    .send(Inbound::Command { link, seq, command })
                    .await
                    .is_err()
                {
                    return Ok(());
                }
            }
            ClientMessage::Ping => {
                if let Some(outbox) = pongs.upgrade() {
                    let _ = outbox.try_send(pong.clone());
                }
            }
            ClientMessage::Hello { .. } => return Err(RoomError::MalformedMessage),
        }
    }
}

async fn write_loop(writer: &mut OwnedWriteHalf, queued: &mut mpsc::Receiver<Frame>) {
    while let Some(frame) = queued.recv().await {
        if !matches!(
            timeout(WRITE_TIMEOUT, writer.write_all(&frame)).await,
            Ok(Ok(()))
        ) {
            return;
        }
    }
}

struct FrameReader<'a> {
    reader: &'a mut OwnedReadHalf,
    decoder: FrameDecoder,
}

impl<'a> FrameReader<'a> {
    const fn new(reader: &'a mut OwnedReadHalf) -> Self {
        Self {
            reader,
            decoder: FrameDecoder::new(MAX_CLIENT_FRAME),
        }
    }

    /// Next message, or `None` when the stream ends.
    async fn next(&mut self) -> Result<Option<ClientMessage>, RoomError> {
        let mut chunk = [0; 2048];
        loop {
            let frame = self
                .decoder
                .next_frame()
                .map_err(|_| RoomError::MalformedMessage)?;
            if let Some(payload) = frame {
                let message = serde_json::from_slice(&payload);
                return message.map(Some).map_err(|_| RoomError::MalformedMessage);
            }
            match self.reader.read(&mut chunk).await {
                Ok(0) | Err(_) => return Ok(None),
                Ok(count) => self.decoder.push(&chunk[..count]),
            }
        }
    }
}

/// Token bucket. Humans never notice it; a runaway script does.
pub(crate) struct Allowance {
    per_second: f64,
    burst: f64,
    tokens: f64,
    refilled: Instant,
}

impl Allowance {
    pub fn new(per_second: f64, burst: f64) -> Self {
        Self {
            per_second,
            burst,
            tokens: burst,
            refilled: Instant::now(),
        }
    }

    pub fn take(&mut self) -> bool {
        let now = Instant::now();
        let earned = now.duration_since(self.refilled).as_secs_f64() * self.per_second;
        self.tokens = (self.tokens + earned).min(self.burst);
        self.refilled = now;
        if self.tokens < 1.0 {
            return false;
        }
        self.tokens -= 1.0;
        true
    }
}
