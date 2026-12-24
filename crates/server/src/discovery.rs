//! Answers players of the same network who are looking for rooms.

use std::net::{IpAddr, SocketAddr};
use std::time::Duration;

use sa_protocol::{MAX_DATAGRAM, RoomAnnouncement, RoomQuery};
use tokio::net::UdpSocket;
use tokio::time::sleep;

use crate::net::Allowance;

/// More than any group needs. The rest is dropped, so nobody can use the server to flood
/// someone else.
const ANSWERS_PER_SECOND: f64 = 10.0;
const ANSWER_BURST: f64 = 20.0;

pub struct Beacon {
    socket: UdpSocket,
    allowance: Allowance,
}

impl Beacon {
    /// Listens only at the address of the room. Without the port the game goes on: people
    /// type the address.
    pub async fn bind(ip: IpAddr, port: u16) -> Option<Self> {
        match UdpSocket::bind((ip, port)).await {
            Ok(socket) => Some(Self {
                socket,
                allowance: Allowance::new(ANSWERS_PER_SECOND, ANSWER_BURST),
            }),
            Err(error) => {
                tracing::warn!(port, %error, "rooms cannot be discovered");
                None
            }
        }
    }

    pub fn local_addr(&self) -> std::io::Result<SocketAddr> {
        self.socket.local_addr()
    }

    /// Waits for the next question that deserves an answer. Safe to cancel.
    pub async fn next_query(&mut self) -> SocketAddr {
        // One byte more than allowed, to tell a full datagram from a truncated one.
        let mut buffer = [0; MAX_DATAGRAM + 1];
        loop {
            match self.socket.recv_from(&mut buffer).await {
                Ok((length, peer)) => {
                    let is_ours = RoomQuery::parse(&buffer[..length]).is_some();
                    if is_ours && self.allowance.take() {
                        return peer;
                    }
                }
                // Windows reports here that an earlier answer found nobody, and also refuses
                // datagrams larger than the buffer.
                Err(_) => sleep(Duration::from_millis(10)).await,
            }
        }
    }

    pub async fn answer(&self, peer: SocketAddr, room: &RoomAnnouncement) {
        if let Err(error) = self.socket.send_to(&room.datagram(), peer).await {
            tracing::debug!(%error, "discovery answer not sent");
        }
    }
}

/// Never resolves without a beacon.
pub async fn next_query(beacon: &mut Option<Beacon>) -> SocketAddr {
    match beacon {
        Some(beacon) => beacon.next_query().await,
        None => std::future::pending().await,
    }
}
