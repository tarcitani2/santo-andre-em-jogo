use serde::{Deserialize, Serialize};

macro_rules! id {
    ($(#[$meta:meta])* $name:ident($inner:ty)) => {
        $(#[$meta])*
        #[derive(
            Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize,
        )]
        #[serde(transparent)]
        pub struct $name(pub $inner);
    };
}

id!(
    /// Seat number inside the room, from zero.
    PlayerId(u8)
);
id!(
    /// Position in the board's list of ownable properties.
    PropertyId(u8)
);
id!(
    /// A public dispute over a set of properties.
    NegotiationId(u32)
);
id!(
    /// One offer inside a negotiation.
    OfferId(u32)
);
id!(
    /// A signed loan. Only its two sides know it.
    LoanId(u32)
);
id!(
    /// A public loan proposal that still needs one signature.
    ProposalId(u32)
);
id!(
    /// A request to build, waiting for the owner of a neighbouring street.
    RequestId(u32)
);
id!(
    /// A public notice of sale.
    ListingId(u32)
);
id!(
    /// One physical card. Whoever knows it knows which card it is.
    CardId(u32)
);

impl PropertyId {
    #[must_use]
    pub const fn index(self) -> usize {
        self.0 as usize
    }
}
