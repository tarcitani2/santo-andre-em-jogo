//! Finding rooms in the same network, over UDP. A convenience: joining by address always works.

use serde::{Deserialize, Serialize};

use crate::{PROTOCOL_VERSION, clean_name};

pub const DISCOVERY_PORT: u16 = 40_241;
/// Anything larger is not ours.
pub const MAX_DATAGRAM: usize = 512;

const MAGIC: &str = "santo-andre-em-jogo";

/// "Who has a room open?"
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct RoomQuery {
    magic: String,
    pub protocol: u32,
}

/// Sent only to whoever asked. It says nothing that a refused guest would not learn.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct RoomAnnouncement {
    magic: String,
    pub protocol: u32,
    pub name: String,
    pub players: u8,
    pub max_players: u8,
    pub has_password: bool,
    pub in_match: bool,
    /// TCP port of the room, at the address that sent this datagram.
    pub address_port: u16,
}

/// An announcement as the player sees it.
#[derive(Clone, Debug, PartialEq, Eq, Serialize)]
pub struct FoundRoom {
    /// `ip:port`, ready to join.
    pub address: String,
    pub name: String,
    pub players: u8,
    pub max_players: u8,
    pub has_password: bool,
    pub in_match: bool,
    /// Whether both sides run versions that understand each other.
    pub compatible: bool,
}

impl RoomQuery {
    /// The question, ready to send.
    #[must_use]
    pub fn datagram() -> Vec<u8> {
        let query = Self {
            magic: MAGIC.into(),
            protocol: PROTOCOL_VERSION,
        };
        serde_json::to_vec(&query).unwrap_or_default()
    }

    /// Nothing when the datagram is not a question from this game, of any version.
    #[must_use]
    pub fn parse(datagram: &[u8]) -> Option<Self> {
        let query: Self = read(datagram)?;
        (query.magic == MAGIC).then_some(query)
    }
}

impl RoomAnnouncement {
    #[must_use]
    pub fn new(name: String, players: u8, max_players: u8, address_port: u16) -> Self {
        Self {
            magic: MAGIC.into(),
            protocol: PROTOCOL_VERSION,
            name,
            players,
            max_players,
            has_password: false,
            in_match: false,
            address_port,
        }
    }

    #[must_use]
    pub fn datagram(&self) -> Vec<u8> {
        serde_json::to_vec(self).unwrap_or_default()
    }

    /// Reads an answer that arrived from `ip`. The name goes to a screen, so it has to pass
    /// the same checks as any other.
    #[must_use]
    pub fn parse(datagram: &[u8], ip: std::net::IpAddr) -> Option<FoundRoom> {
        let answer: Self = read(datagram)?;
        if answer.magic != MAGIC || answer.address_port == 0 {
            return None;
        }
        Some(FoundRoom {
            address: std::net::SocketAddr::new(ip, answer.address_port).to_string(),
            name: clean_name(&answer.name).ok()?,
            players: answer.players,
            max_players: answer.max_players,
            has_password: answer.has_password,
            in_match: answer.in_match,
            compatible: answer.protocol == PROTOCOL_VERSION,
        })
    }
}

fn read<'a, T: Deserialize<'a>>(datagram: &'a [u8]) -> Option<T> {
    if datagram.len() > MAX_DATAGRAM {
        return None;
    }
    serde_json::from_slice(datagram).ok()
}

#[cfg(test)]
mod tests {
    use std::net::{IpAddr, Ipv4Addr};

    use super::*;

    const HOST: IpAddr = IpAddr::V4(Ipv4Addr::new(10, 42, 0, 8));

    #[test]
    fn an_answer_becomes_an_address_to_join() {
        let answer = RoomAnnouncement::new("Sala da Ana".into(), 2, 6, 40_240);
        let room = RoomAnnouncement::parse(&answer.datagram(), HOST).unwrap();
        assert_eq!(room.address, "10.42.0.8:40240");
        assert!(room.compatible);
        let old = RoomAnnouncement {
            protocol: 1,
            ..answer
        };
        let room = RoomAnnouncement::parse(&old.datagram(), HOST).unwrap();
        assert!(
            !room.compatible,
            "shown, so that people know they have to update"
        );
    }

    #[test]
    fn strange_datagrams_are_ignored() {
        assert!(RoomQuery::parse(&RoomQuery::datagram()).is_some());
        let huge = [RoomQuery::datagram(), vec![b' '; MAX_DATAGRAM]].concat();
        let other = br#"{"magic":"outro-jogo","protocol":3}"#.to_vec();
        for wrong in [Vec::new(), b"{}".to_vec(), vec![0xff; 40], other, huge] {
            assert_eq!(RoomQuery::parse(&wrong), None);
        }
        let named = |name: &str, port| {
            let answer = RoomAnnouncement::new(name.into(), 1, 6, port);
            RoomAnnouncement::parse(&answer.datagram(), HOST)
        };
        assert!(named("Sala", 1).is_some());
        assert!(named("Sala", 0).is_none());
        assert!(named("Sala\u{202e}alaS", 1).is_none());
    }
}
