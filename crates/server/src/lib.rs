//! Match server. [`room`] holds every decision and does no I/O; [`net`] and [`web`] only move
//! bytes and supply the time. [`discovery`] helps people find the room; [`ws`] speaks RFC 6455.

pub mod config;
pub mod discovery;
pub mod net;
pub mod room;
pub mod web;
pub mod ws;
