use std::net::{IpAddr, Ipv4Addr};
use std::sync::Arc;

use sa_gameplay::{Board, Rules};
use sa_protocol::{DEFAULT_PORT, clean_name};
use serde::Deserialize;

const PLAYERS: std::ops::RangeInclusive<u8> = 2..=6;
const MAX_PASSWORD_BYTES: usize = 64;

/// Settings of one room. In managed mode they arrive as one JSON line on standard input,
/// which keeps the password and the host token out of the process list.
#[derive(Clone, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct ServerConfig {
    pub bind: IpAddr,
    /// Another free port is used when this one is taken.
    pub port: u16,
    pub room_name: String,
    pub max_players: u8,
    pub password: Option<String>,
    /// When present, only the client that knows it becomes the host.
    pub host_token: Option<String>,
}

impl Default for ServerConfig {
    fn default() -> Self {
        Self {
            bind: IpAddr::V4(Ipv4Addr::LOCALHOST),
            port: DEFAULT_PORT,
            room_name: "Sala de teste".into(),
            max_players: 6,
            password: None,
            host_token: None,
        }
    }
}

impl ServerConfig {
    pub fn validated(mut self) -> Result<Self, String> {
        self.room_name = clean_name(&self.room_name).map_err(|error| error.to_string())?;
        if !PLAYERS.contains(&self.max_players) {
            return Err(format!(
                "max_players must be 2 to 6, got {}",
                self.max_players
            ));
        }
        self.password = self.password.filter(|password| !password.is_empty());
        if self
            .password
            .as_ref()
            .is_some_and(|password| password.len() > MAX_PASSWORD_BYTES)
        {
            return Err("password is too long".into());
        }
        Ok(self)
    }
}

/// Board and numbers used by the matches. Built into the binary: one file to ship.
#[derive(Clone, Debug)]
pub struct Content {
    pub board: Arc<Board>,
    pub rules: Arc<Rules>,
}

impl Content {
    pub fn embedded() -> Result<Self, String> {
        let board = include_str!("../../../data/board/prototype.json");
        let rules = include_str!("../../../data/economy/prototype.json");
        Ok(Self {
            board: Arc::new(Board::from_json(board).map_err(|error| error.to_string())?),
            rules: Arc::new(serde_json::from_str(rules).map_err(|error| error.to_string())?),
        })
    }
}
