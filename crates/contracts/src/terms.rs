use std::collections::BTreeSet;

use sa_domain::{CardId, LoanId, Money, PropertyId};
use serde::{Deserialize, Serialize};

use crate::ContractError;

/// Visits without rent to a property of whoever grants them.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Pass {
    pub property: PropertyId,
    pub visits: u8,
}

/// Part of the rent of a property of whoever grants it, in basis points.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Share {
    pub property: PropertyId,
    pub bps: u16,
}

/// What one side hands over.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Bundle {
    pub cash: Money,
    pub properties: BTreeSet<PropertyId>,
    #[serde(default)]
    pub cards: BTreeSet<CardId>,
    /// Credits: the right to receive what is left of a loan.
    #[serde(default)]
    pub loans: BTreeSet<LoanId>,
    #[serde(default)]
    pub passes: BTreeSet<Pass>,
    #[serde(default)]
    pub shares: BTreeSet<Share>,
}

impl Bundle {
    /// The same bundle without the money.
    #[must_use]
    pub fn assets(&self) -> Self {
        Self {
            cash: Money::ZERO,
            ..self.clone()
        }
    }

    /// Properties whose rent this bundle gives away, whole or in part.
    pub fn granted(&self) -> impl Iterator<Item = PropertyId> {
        let passes = self.passes.iter().map(|pass| pass.property);
        passes.chain(self.shares.iter().map(|share| share.property))
    }

    /// Whether nothing of `other` is missing here.
    fn includes(&self, other: &Self) -> bool {
        let has_pass = |wanted: &Pass| {
            let mut passes = self.passes.iter();
            passes.any(|it| it.property == wanted.property && it.visits >= wanted.visits)
        };
        let has_share = |wanted: &Share| {
            let mut shares = self.shares.iter();
            shares.any(|it| it.property == wanted.property && it.bps >= wanted.bps)
        };
        self.cash >= other.cash
            && self.properties.is_superset(&other.properties)
            && self.cards.is_superset(&other.cards)
            && self.loans.is_superset(&other.loans)
            && other.passes.iter().all(has_pass)
            && other.shares.iter().all(has_share)
    }

    /// Whether this bundle depends on the property in any way.
    #[must_use]
    pub fn mentions(&self, property: PropertyId) -> bool {
        self.properties.contains(&property) || self.granted().any(|granted| granted == property)
    }

    /// Each grant gives something, and there is one of each type per property.
    fn has_valid_grants(&self) -> bool {
        let passes: BTreeSet<_> = self.passes.iter().map(|pass| pass.property).collect();
        let shares: BTreeSet<_> = self.shares.iter().map(|share| share.property).collect();
        passes.len() == self.passes.len()
            && shares.len() == self.shares.len()
            && self.passes.iter().all(|pass| pass.visits > 0)
            && self.shares.iter().all(|share| share.bps > 0)
    }
}

/// The whole deal, from the point of view of the person who wants the property.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Terms {
    /// Buyer to owner. May be empty: donations are allowed.
    pub gives: Bundle,
    /// Owner to buyer. Always includes something besides money.
    pub receives: Bundle,
}

impl Terms {
    /// Checks what can be judged without knowing who owns what.
    pub fn validate(&self) -> Result<(), ContractError> {
        let (gives, receives) = (&self.gives, &self.receives);
        if receives.assets() == Bundle::default() {
            return Err(ContractError::NothingRequested);
        }
        if !gives.cash.is_zero() && !receives.cash.is_zero() {
            return Err(ContractError::CashBothWays);
        }
        if !gives.properties.is_disjoint(&receives.properties)
            || !gives.cards.is_disjoint(&receives.cards)
            || !gives.loans.is_disjoint(&receives.loans)
        {
            return Err(ContractError::SamePropertyBothWays);
        }
        if !gives.has_valid_grants() || !receives.has_valid_grants() {
            return Err(ContractError::InvalidGrant);
        }
        Ok(())
    }

    /// Whether the owner gets at least what `earlier` promised, for no more in return. Whoever
    /// covers may only go up, as in any auction.
    #[must_use]
    pub fn honors(&self, earlier: &Self) -> bool {
        self.gives.includes(&earlier.gives) && earlier.receives.includes(&self.receives)
    }

    #[must_use]
    pub fn mentions(&self, property: PropertyId) -> bool {
        self.gives.mentions(property) || self.receives.mentions(property)
    }
}
