use std::fmt;

use sa_contracts::ContractError;
use sa_domain::MoneyError;

sa_domain::error_codes! {
    pub enum RuleError {
        NotInMatch => "not_in_match",
        OutOfMatch => "out_of_match",
        MatchFinished => "match_finished",
        NotYourTurn => "not_your_turn",
        WrongPhase => "wrong_phase",
        WindowOpen => "window_open",
        CanStillPay => "can_still_pay",
        TitleUnavailable => "title_unavailable",
        TooManyOffers => "too_many_offers",
        ProposalLimit => "proposal_limit",
        JustRefused => "just_refused",
        TooManyCounters => "too_many_counters",
        TooManyDisputes => "too_many_disputes",
        MustHonor => "must_honor",
        UnknownNegotiation => "unknown_negotiation",
        NotYourCredit => "not_your_credit",
        NotYourDebt => "not_your_debt",
        BankNeverNegotiates => "bank_never_negotiates",
        InvalidAmount => "invalid_amount",
        InvalidInstallments => "invalid_installments",
        CreditDenied => "credit_denied",
        CreditTooSoon => "credit_too_soon",
        TooManyLoans => "too_many_loans",
        UnknownProposal => "unknown_proposal",
        NoCollateral => "no_collateral",
        Mortgaged => "mortgaged",
        NotYourProperty => "not_your_property",
        NotAStreet => "not_a_street",
        MissingPermit => "missing_permit",
        InvalidNeighbor => "invalid_neighbor",
        OtherBuildingKind => "other_building_kind",
        MaxLevel => "max_level",
        AlreadyBuilt => "already_built",
        NotOnTheStreet => "not_on_the_street",
        NoBuilding => "no_building",
        Jailed => "jailed",
        NotJailed => "not_jailed",
        UnknownCard => "unknown_card",
        InvalidTarget => "invalid_target",
        OnlyInReaction => "only_in_reaction",
        NotADefense => "not_a_defense",
        NoAttack => "no_attack",
        WorksHalted => "works_halted",
        HiddenItem => "hidden_item",
        ItemUnavailable => "item_unavailable",
        TooManyShares => "too_many_shares",
        HandFull => "hand_full",
        UnknownSale => "unknown_sale",
        InvalidSetup => "invalid_setup",
        InvalidGoals => "invalid_goals",
    }
}

/// Why a command was refused. The match state is untouched whenever this is returned.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum GameError {
    Rule(RuleError),
    Contract(ContractError),
    Money(MoneyError),
}

impl GameError {
    #[must_use]
    pub const fn code(self) -> &'static str {
        match self {
            Self::Rule(error) => error.code(),
            Self::Contract(error) => error.code(),
            Self::Money(error) => error.code(),
        }
    }
}

impl fmt::Display for GameError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(self.code())
    }
}

impl std::error::Error for GameError {}

impl From<RuleError> for GameError {
    fn from(error: RuleError) -> Self {
        Self::Rule(error)
    }
}

impl From<ContractError> for GameError {
    fn from(error: ContractError) -> Self {
        Self::Contract(error)
    }
}

impl From<MoneyError> for GameError {
    fn from(error: MoneyError) -> Self {
        Self::Money(error)
    }
}
