//! Bridge between Godot and the match server. Carries intentions and results and holds no
//! rule: the client never computes an official outcome.

mod convert;
mod game_client;
mod hosted_server;
mod qr;
mod tunnel;

/// The only `unsafe` of the project: godot-rust requires it to register the entry point.
mod entry {
    #![allow(unsafe_code)]

    use godot::prelude::*;

    struct SantoAndreExtension;

    // SAFETY: the default initialization is used, with no manual FFI.
    #[gdextension]
    unsafe impl ExtensionLibrary for SantoAndreExtension {}
}
