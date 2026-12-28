use std::net::{IpAddr, Ipv4Addr};
use std::path::PathBuf;

use sa_gameplay::{Day, MAX_PLAYERS};
use sa_protocol::{DEFAULT_PORT, clean_name};
use serde::Deserialize;

pub const DEFAULT_WEB_PORT: u16 = 40_241;

const PLAYERS: std::ops::RangeInclusive<usize> = 2..=MAX_PLAYERS;
const MAX_PASSWORD_BYTES: usize = 64;

/// Settings of one room. In managed mode they arrive as one JSON line on standard input,
/// which keeps the password and the host token out of the process list.
#[derive(Clone, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct ServerConfig {
    pub bind: IpAddr,
    /// Another free port is used when this one is taken.
    pub port: u16,
    /// Optional HTTP/WebSocket port for mobile browser clients.
    pub web_port: Option<u16>,
    /// Static directory served by the optional HTTP endpoint.
    pub web_dir: Option<PathBuf>,
    pub room_name: String,
    pub max_players: u8,
    pub password: Option<String>,
    /// When present, only the client that knows it becomes the host.
    pub host_token: Option<String>,
    /// Whether the host may arrange the table by hand. Never where another computer could
    /// reach it.
    pub dev: bool,
    /// The date at the host's home, for the cards of the holidays.
    pub today: Option<Day>,
}

impl Default for ServerConfig {
    fn default() -> Self {
        Self {
            bind: IpAddr::V4(Ipv4Addr::LOCALHOST),
            port: DEFAULT_PORT,
            web_port: None,
            web_dir: None,
            room_name: "Sala de teste".into(),
            max_players: 8,
            password: None,
            host_token: None,
            dev: false,
            today: None,
        }
    }
}

impl ServerConfig {
    pub fn validated(mut self) -> Result<Self, String> {
        self.room_name = clean_name(&self.room_name).map_err(|error| error.to_string())?;
        if !PLAYERS.contains(&self.max_players.into()) {
            return Err(format!(
                "max_players must be 2 to {MAX_PLAYERS}, got {}",
                self.max_players
            ));
        }
        if self.dev && !self.bind.is_loopback() {
            return Err("the developer mode needs a local address".into());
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
