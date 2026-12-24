//! Match rules: board, turns, negotiations in context, insolvency and private views.
//!
//! Deterministic by construction: the seed and the logical time come from the caller.

mod autopilot;
mod board;
mod command;
mod content;
mod error;
mod event;
mod game;
mod goals;
mod rules;
pub mod simulation;
mod view;

pub use board::{Board, BoardError, Neighborhood, Property, PropertyKind, Sector, Space};
pub use command::GameCommand;
pub use content::{Content, ContentError};
pub use error::{GameError, RuleError};
pub use event::{CloseReason, GameEvent, ReleaseReason};
pub use game::{Building, Debt, Game, Phase};
pub use goals::{FinishReason, Goals, Standing};
pub use rules::{CreditRules, JailRules, Rules, WorksEffect, WorksKind, WorksRules};
pub use view::{
    BuildOption, CreditOffer, CreditView, LoanProposal, LoanView, NegotiationView, OfferView,
    PermitRequest, PlayerView, PropertyView, PublicPlayer, StageView,
};
