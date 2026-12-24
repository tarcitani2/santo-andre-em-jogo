//! Wire contract between the server and its clients. Bump [`PROTOCOL_VERSION`] on any change
//! that an older build would misread.

mod codes;
mod framing;
mod message;
mod name;

pub use codes::{RoomError, all_error_codes};
pub use framing::{FrameDecoder, FrameError, encode_frame};
pub use message::{
    ClientMessage, Entry, MatchStart, MemberView, PauseView, RoomCommand, RoomStage, RoomView,
    ServerMessage,
};
pub use name::clean_name;

// Vocabulary of the messages, so clients depend on this crate and never on the rules.
pub use sa_contracts::{Bundle, Terms};
pub use sa_domain::{Money, NegotiationId, OfferId, PlayerId, PropertyId};
pub use sa_gameplay::{GameCommand, GameEvent, Goals, PlayerView};

pub const PROTOCOL_VERSION: u32 = 2;
pub const DEFAULT_PORT: u16 = 40_240;

/// Largest payload a client may send. Real commands stay below 1 KiB.
pub const MAX_CLIENT_FRAME: usize = 16 * 1024;
/// Largest payload a server may send. A full view stays below 16 KiB.
pub const MAX_SERVER_FRAME: usize = 256 * 1024;

/// Clients ping at this interval. Both sides give up after [`IDLE_TIMEOUT_MS`] of silence.
pub const PING_INTERVAL_MS: u64 = 5_000;
pub const IDLE_TIMEOUT_MS: u64 = 15_000;

pub const AVATAR_COUNT: u8 = 6;
