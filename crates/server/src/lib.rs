//! Match server. [`room`] holds every decision and does no I/O; [`net`] only moves bytes and
//! supplies the time.

pub mod config;
pub mod net;
pub mod room;
