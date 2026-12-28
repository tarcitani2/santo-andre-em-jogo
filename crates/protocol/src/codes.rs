use sa_contracts::ContractError;
use sa_domain::MoneyError;
use sa_gameplay::RuleError;

sa_domain::error_codes! {
    /// Refusals that belong to the room or the connection, not to the match rules.
    pub enum RoomError {
        IncompatibleProtocol => "incompatible_protocol",
        WrongPassword => "wrong_password",
        TooManyAttempts => "too_many_attempts",
        RoomFull => "room_full",
        MatchInProgress => "match_in_progress",
        InvalidName => "invalid_name",
        NameTaken => "name_taken",
        UnknownSession => "unknown_session",
        HostOnly => "host_only",
        NotReady => "not_ready",
        NotEnoughPlayers => "not_enough_players",
        MatchPaused => "match_paused",
        NoMatch => "no_match",
        CharacterUnavailable => "character_unavailable",
        CannotVote => "cannot_vote",
        CannotKick => "cannot_kick",
        Kicked => "kicked",
        VoteTooEarly => "vote_too_early",
        StaleCommand => "stale_command",
        MalformedMessage => "malformed_message",
        RateLimited => "rate_limited",
        SessionReplaced => "session_replaced",
        DevOnly => "dev_only",
        RoomClosed => "room_closed",
    }
}

/// Every code a server can send, so the client can prove it translates all of them.
pub fn all_error_codes() -> impl Iterator<Item = &'static str> {
    let room = RoomError::ALL.iter().map(|error| error.code());
    let rule = RuleError::ALL.iter().map(|error| error.code());
    let contract = ContractError::ALL.iter().map(|error| error.code());
    let money = MoneyError::ALL.iter().map(|error| error.code());
    room.chain(rule).chain(contract).chain(money)
}
