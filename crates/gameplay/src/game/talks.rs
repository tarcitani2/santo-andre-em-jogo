//! How much each one may ask of the others, so that nobody holds the table with proposals.

use std::collections::{BTreeMap, BTreeSet};

use sa_contracts::{Pass, Stage, Terms};
use sa_domain::{Money, NegotiationId, PlayerId, PropertyId, ProposalId};

use super::{Game, Phase};
use crate::RuleError;

/// Counted since the turn last changed, except the refusals.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub(super) struct Talks {
    sent: BTreeMap<PlayerId, u8>,
    disputes: u8,
    refusals: Vec<Refusal>,
    promises: Vec<Promise>,
}

/// Whoever offers something has to stand by it for a whole lap of the table.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Promise {
    by: PlayerId,
    about: Promised,
    /// Seats that the turn still has to go through.
    seats_left: usize,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) enum Promised {
    Deal(NegotiationId),
    Loan(ProposalId),
}

/// Somebody said no. Whoever asked waits for their own turn to ask the same again.
#[derive(Clone, Debug, PartialEq, Eq)]
struct Refusal {
    from: PlayerId,
    to: PlayerId,
    about: Subject,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(super) enum Subject {
    /// What was wanted. The price does not make it another proposal.
    Trade(BTreeSet<PropertyId>),
    Loan,
    /// There is no counteroffer to a permit, so paying more is another proposal.
    Permit {
        property: PropertyId,
        fee: Money,
        pass: Option<Pass>,
    },
}

impl Subject {
    fn repeats(&self, refused: &Self) -> bool {
        match (self, refused) {
            (
                Self::Permit {
                    property,
                    fee,
                    pass,
                },
                Self::Permit {
                    property: old_property,
                    fee: old_fee,
                    pass: old_pass,
                },
            ) => {
                let is_better = fee > old_fee || (pass.is_some() && old_pass.is_none());
                property == old_property && !is_better
            }
            _ => self == refused,
        }
    }
}

impl Game {
    /// Every kind of proposal comes out of the same allowance.
    pub(super) fn count_proposal(&mut self, by: PlayerId) -> Result<(), RuleError> {
        if self.proposals_left(by) == 0 {
            return Err(RuleError::ProposalLimit);
        }
        *self.talks.sent.entry(by).or_default() += 1;
        Ok(())
    }

    pub(crate) fn proposals_left(&self, player: PlayerId) -> u8 {
        let sent = self.talks.sent.get(&player).copied().unwrap_or(0);
        self.content.rules.talks.per_turn.saturating_sub(sent)
    }

    pub(super) fn check_not_refused(
        &self,
        from: PlayerId,
        to: PlayerId,
        about: &Subject,
    ) -> Result<(), RuleError> {
        let is_same = |it: &Refusal| it.from == from && it.to == to && about.repeats(&it.about);
        if self.talks.refusals.iter().any(is_same) {
            return Err(RuleError::JustRefused);
        }
        Ok(())
    }

    pub(super) fn note_refusal(&mut self, from: PlayerId, to: PlayerId, about: Subject) {
        self.talks.refusals.push(Refusal { from, to, about });
    }

    /// The terms on the table are of `by` from now on.
    pub(super) fn promise(&mut self, by: PlayerId, about: Promised) {
        self.talks.promises.retain(|it| it.about != about);
        self.talks.promises.push(Promise {
            by,
            about,
            seats_left: self.players.len(),
        });
    }

    /// Whether whoever made this offer still cannot take it back.
    pub(crate) fn is_firm_deal(&self, id: NegotiationId) -> bool {
        let mut promises = self.talks.promises.iter();
        promises.any(|it| it.about == Promised::Deal(id))
    }

    pub(super) fn check_may_withdraw(
        &self,
        by: PlayerId,
        about: Promised,
    ) -> Result<(), RuleError> {
        let mut promises = self.talks.promises.iter();
        if promises.any(|it| it.about == about && it.by == by) {
            return Err(RuleError::MustHonor);
        }
        Ok(())
    }

    /// What is in a dispute, or was offered to somebody, stays as it is. Whoever cannot pay a debt
    /// may use everything that is not in front of the whole table.
    pub(super) fn check_not_tied(
        &self,
        involves: impl Fn(&Terms) -> bool,
    ) -> Result<(), RuleError> {
        if self.is_in_dispute(&involves) {
            return Err(RuleError::WindowOpen);
        }
        if matches!(self.phase, Phase::AwaitingPayment { .. }) {
            return Ok(());
        }
        let is_tied = self.talks.promises.iter().any(|promise| {
            let Promised::Deal(id) = promise.about else {
                return false;
            };
            let mut deals = self.negotiations.iter();
            let open = deals.find(|it| it.id() == id && matches!(it.stage(), Stage::Open { .. }));
            open.is_some_and(|deal| {
                let Some(offer) = deal.opening() else {
                    return false;
                };
                let promised = if promise.by == deal.buyer() {
                    &offer.terms.gives
                } else {
                    &offer.terms.receives
                };
                involves(&Terms {
                    gives: promised.clone(),
                    ..Terms::default()
                })
            })
        });
        if is_tied {
            return Err(RuleError::MustHonor);
        }
        Ok(())
    }

    /// The dice wait for each dispute, so there cannot be one after the other.
    pub(super) fn count_dispute(&mut self) -> Result<(), RuleError> {
        if self.talks.disputes >= self.content.rules.talks.disputes_per_turn {
            return Err(RuleError::TooManyDisputes);
        }
        self.talks.disputes += 1;
        Ok(())
    }

    /// The turn got to `seat`: everybody may talk again, and `seat` may insist.
    pub(super) fn renew_talks(&mut self, seat: PlayerId) {
        self.talks.sent.clear();
        self.talks.disputes = 0;
        self.talks.refusals.retain(|it| it.from != seat);
        self.talks.promises.retain_mut(|it| {
            it.seats_left = it.seats_left.saturating_sub(1);
            it.seats_left > 0
        });
    }
}
