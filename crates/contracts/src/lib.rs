//! Public offers over properties and the dispute window that follows an initial acceptance.
//!
//! This crate decides *who agreed to what*. It never touches balances or titles:
//! the caller revalidates and executes the chosen [`Offer`].

mod negotiation;
mod terms;

pub use negotiation::{Negotiation, Offer, Stage, WindowOutcome};
pub use terms::{Bundle, Pass, Share, Terms};

sa_domain::error_codes! {
    pub enum ContractError {
        SelfDealing => "offer_to_self",
        NothingRequested => "offer_without_property",
        CashBothWays => "offer_cash_both_ways",
        SamePropertyBothWays => "offer_property_both_ways",
        InvalidGrant => "offer_invalid_grant",
        DifferentSubject => "offer_different_subject",
        NotYourDecision => "offer_not_your_decision",
        StaleVersion => "offer_stale_version",
        WrongStage => "offer_wrong_stage",
        WindowClosed => "offer_window_closed",
        UnknownOffer => "offer_unknown",
        LowerBid => "offer_lower_bid",
    }
}
