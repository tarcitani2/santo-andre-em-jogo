//! Match rules: board, turns, negotiations in context, insolvency and private views.
//!
//! Deterministic by construction: the seed and the logical time come from the caller.

mod autopilot;
mod board;
mod cards;
mod city;
mod command;
mod content;
mod error;
mod event;
mod game;
mod goals;
mod rules;
mod season;
pub mod simulation;
mod train;
mod view;

pub use board::{Board, BoardError, Neighborhood, Property, PropertyKind, Sector, Space};
pub use cards::{
    AdvantageEffect, CardKind, ChanceCard, ChanceCards, DefenseEffect, ImmediateEffect,
    SabotageEffect, StreetEffect,
};
pub use city::{CityEffect, CityEvent, Duration, Scope, Weather, WorksRisk};
pub use command::GameCommand;
pub use content::{Content, ContentError};
pub use error::{GameError, RuleError};
pub use event::{CloseReason, GameEvent, ReleaseReason};
pub use game::{Building, Debt, Game, MAX_PLAYERS, Phase, TableChange};
pub use goals::{FinishReason, Goals, Standing};
pub use rules::{
    CreditRules, CreditTier, JailRules, NameRules, Rules, TalksRules, WorksEffect, WorksKind,
    WorksRules,
};
pub use season::{Day, Season, season_of};
pub use train::{Gift, GiftTrain, GoldenGift, OpenedGift, PackedGift};
pub use view::{
    AttackView, BillView, BuildOption, CardView, CityEventView, CityView, CreditOffer, CreditView,
    EffectView, GiftTrainView, LoanProposal, LoanView, NegotiationView, OfferView, PassView,
    PermitRequest, PlayerView, PropertyView, PublicPlayer, SaleView, ShareView, ShownItems,
    StageView,
};
