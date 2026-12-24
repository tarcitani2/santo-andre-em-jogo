//! TCP edge: accepts connections, enforces limits and feeds a single queue into the room.

use std::collections::HashMap;
use std::io;
use std::time::Duration;

use sa_protocol::{
    ClientMessage, Entry, FrameDecoder, IDLE_TIMEOUT_MS, MAX_CLIENT_FRAME, PROTOCOL_VERSION,
    RoomCommand, RoomError, ServerMessage, encode_frame,
};
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::tcp::{OwnedReadHalf, OwnedWriteHalf};
use tokio::net::{TcpListener, TcpStream};
use tokio::sync::mpsc;
use tokio::task::JoinSet;
use tokio::time::{Instant, sleep, sleep_until, timeout};

use crate::config::ServerConfig;
use crate::discovery::{Beacon, next_query};
use crate::room::{LinkId, Output, Room, WallMs};

const MAX_CONNECTIONS: usize = 16;
/// Messages waiting for one client. A client that falls further behind is disconnected.
const OUTBOX_MESSAGES: usize = 64;
const INBOX_MESSAGES: usize = 256;
const HELLO_TIMEOUT: Duration = Duration::from_secs(5);
const WRITE_TIMEOUT: Duration = Duration::from_secs(10);
const FAREWELL_TIMEOUT: Duration = Duration::from_secs(1);
const MESSAGES_PER_SECOND: f64 = 20.0;
const MESSAGE_BURST: f64 = 40.0;

type Frame = Vec<u8>;

enum Inbound {
    Enter {
        link: LinkId,
        entry: Entry,
        outbox: mpsc::Sender<Frame>,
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

/// Binds the configured port, or any free one when it is taken or reserved by Windows.
pub async fn bind(config: &ServerConfig) -> io::Result<TcpListener> {
    match TcpListener::bind((config.bind, config.port)).await {
        Err(error)
            if matches!(
                error.kind(),
                io::ErrorKind::AddrInUse | io::ErrorKind::PermissionDenied
            ) =>
        {
            tracing::warn!(port = config.port, %error, "port unavailable, choosing another");
            TcpListener::bind((config.bind, 0)).await
        }
        result => result,
    }
}

/// Runs the room until the host closes it or `stop` completes.
pub async fn serve(
    listener: TcpListener,
    mut beacon: Option<Beacon>,
    mut room: Room,
    stop: impl Future<Output = ()>,
) {
    let started = Instant::now();
    let wall = || -> WallMs { u64::try_from(started.elapsed().as_millis()).unwrap_or(WallMs::MAX) };
    let (inbox_sender, mut inbox) = mpsc::channel(INBOX_MESSAGES);
    let mut links = Links::default();
    let mut connections = JoinSet::new();
    let mut last_link = 0;
    let port = listener.local_addr().map_or(0, |address| address.port());
    tokio::pin!(stop);

    loop {
        let wake = room
            .next_deadline(wall())
            .map(|at| started + Duration::from_millis(at));
        tokio::select! {
            () = &mut stop => break,
            accepted = listener.accept() => match accepted {
                Ok((stream, peer)) if connections.len() < MAX_CONNECTIONS => {
                    last_link += 1;
                    tracing::info!(link = last_link, %peer, "connection accepted");
                    connections.spawn(connection(stream, LinkId(last_link), inbox_sender.clone()));
                }
                Ok((_, peer)) => tracing::warn!(%peer, "too many connections"),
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
    let farewell = async { while connections.join_next().await.is_some() {} };
    let _ = timeout(FAREWELL_TIMEOUT * 2, farewell).await;
}

#[derive(Default)]
struct Links(HashMap<LinkId, mpsc::Sender<Frame>>);

impl Links {
    fn dispatch(&mut self, room: &mut Room, inbound: Inbound, now: WallMs) {
        match inbound {
            Inbound::Enter {
                link,
                entry,
                outbox,
            } => {
                self.0.insert(link, outbox);
                match room.enter(link, entry, now) {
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
                self.0.remove(&link);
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
                        self.0.remove(&link);
                        room.disconnected(link, now);
                    }
                }
                Output::Hangup(link, reason) => self.hang_up(link, reason),
                Output::Shutdown => return std::ops::ControlFlow::Break(()),
            }
        }
        std::ops::ControlFlow::Continue(())
    }

    /// Returns false when the client cannot keep up. Unknown links are already closing.
    fn send(&self, link: LinkId, message: &ServerMessage) -> bool {
        let Some(outbox) = self.0.get(&link) else {
            return true;
        };
        match encode_frame(message) {
            Ok(frame) => outbox.try_send(frame).is_ok(),
            Err(error) => {
                tracing::error!(%error, "message not sent");
                true
            }
        }
    }

    /// Dropping the outbox lets the connection flush what is queued and then close.
    fn hang_up(&mut self, link: LinkId, reason: Option<RoomError>) {
        if let Some(reason) = reason {
            self.send(link, &farewell(reason));
        }
        self.0.remove(&link);
    }

    fn close_all(&mut self, reason: RoomError) {
        for link in self.0.keys().copied().collect::<Vec<_>>() {
            self.hang_up(link, Some(reason));
        }
    }
}

fn farewell(reason: RoomError) -> ServerMessage {
    ServerMessage::Closing {
        code: reason.code().into(),
        server_protocol: PROTOCOL_VERSION,
    }
}

async fn connection(stream: TcpStream, link: LinkId, inbox: mpsc::Sender<Inbound>) {
    let _ = stream.set_nodelay(true);
    let (mut reader, mut writer) = stream.into_split();
    let (outbox, mut queued) = mpsc::channel(OUTBOX_MESSAGES);
    let violation = tokio::select! {
        result = read_loop(&mut reader, link, outbox, &inbox) => result.err(),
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
            entry,
            outbox,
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
