//! Match server. [`room`] holds every decision and does no I/O; [`net`] only moves bytes and
//! supplies the time. [`discovery`] helps people find the room.

pub mod config;
pub mod discovery;
pub mod net;
pub mod room;
