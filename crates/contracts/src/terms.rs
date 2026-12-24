use std::collections::BTreeSet;

use sa_domain::{Money, PropertyId};
use serde::{Deserialize, Serialize};

use crate::ContractError;

/// What one side hands over.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Bundle {
    pub cash: Money,
    pub properties: BTreeSet<PropertyId>,
}

/// The whole deal, from the point of view of the person who wants the property.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Terms {
    /// Buyer to owner. May be empty: donations are allowed.
    pub gives: Bundle,
    /// Owner to buyer. Always includes at least one property.
    pub receives: Bundle,
}

impl Terms {
    pub(crate) fn validate(&self) -> Result<(), ContractError> {
        if self.receives.properties.is_empty() {
            return Err(ContractError::NothingRequested);
        }
        if !self.gives.cash.is_zero() && !self.receives.cash.is_zero() {
            return Err(ContractError::CashBothWays);
        }
        if !self.gives.properties.is_disjoint(&self.receives.properties) {
            return Err(ContractError::SamePropertyBothWays);
        }
        Ok(())
    }
}
