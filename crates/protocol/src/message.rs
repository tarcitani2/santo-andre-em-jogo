use sa_domain::{Money, PlayerId, PropertyId};
use sa_gameplay::{Board, CreditRules, GameCommand, GameEvent, Goals, PlayerView, TableChange};
use serde::{Deserialize, Serialize};

/// How a connection asks for a seat.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case", deny_unknown_fields)]
pub enum Entry {
    Join {
        name: String,
        password: Option<String>,
        /// Proves that this client started the server.
        host_token: Option<String>,
        /// Preference. The first free character is used when somebody already has this one.
        character: Option<u8>,
    },
    Resume {
        session_token: String,
    },
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case", deny_unknown_fields)]
pub enum ClientMessage {
    /// Must be the first message.
    Hello {
        protocol: u32,
        entry: Entry,
    },
    /// `seq` grows with every new command. Repeating one returns the original result.
    Command {
        seq: u64,
        command: RoomCommand,
    },
    Ping,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case", deny_unknown_fields)]
pub enum RoomCommand {
    SetReady {
        ready: bool,
    },
    /// Each character belongs to one person at a time.
    SetCharacter {
        character: u8,
    },
    /// The host chooses how the next match can be won.
    SetGoals {
        goals: Goals,
    },
    StartMatch,
    /// Whether to take someone out of the match after a long absence.
    VoteRemoval {
        player: PlayerId,
        remove: bool,
    },
    /// Whether to end the turn of somebody who has been deciding for too long.
    VoteSkip {
        skip: bool,
    },
    /// The host takes somebody out, of the room or of the match. They cannot come back to that seat.
    Kick {
        player: PlayerId,
    },
    /// The host does not wait for whoever dropped. They may still come back.
    GoOn,
    CloseRoom,
    /// For good: whoever only lost the connection says nothing.
    Leave,
    /// Arranges the table. All the steps work or nothing changes. Refused outside a room
    /// opened for the developer mode.
    Dev {
        steps: Vec<DevStep>,
    },
    Play {
        command: Box<GameCommand>,
    },
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "step", rename_all = "snake_case", deny_unknown_fields)]
pub enum DevStep {
    /// A new match with invented people in the empty seats.
    Restart {
        players: u8,
    },
    /// Sees and plays as somebody else from now on.
    Become {
        player: PlayerId,
    },
    /// Whether the other seats play by themselves.
    Bots {
        enabled: bool,
    },
    /// Moves the clock of the match forward.
    Skip {
        ms: u64,
    },
    /// An ordinary move of any seat, judged by the ordinary rules.
    Play {
        player: PlayerId,
        command: Box<GameCommand>,
    },
    /// Plays a card by its name, taking it from the deck when the hand does not have it. The
    /// client never learns the identifiers of other hands.
    UseCard {
        player: PlayerId,
        code: String,
        target_property: Option<PropertyId>,
    },
    Arrange {
        change: TableChange,
    },
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum ServerMessage {
    Welcome {
        server_version: String,
        me: PlayerId,
        /// Secret. Lets this client take its seat back after a drop.
        session_token: String,
        /// Highest `seq` already processed for this seat.
        last_seq: u64,
        room: RoomView,
        current_match: Option<Box<MatchStart>>,
    },
    /// Refusal or farewell. The connection closes right after this message.
    Closing {
        code: String,
        server_protocol: u32,
    },
    RoomChanged {
        room: RoomView,
    },
    MatchStarted {
        start: Box<MatchStart>,
    },
    MatchUpdated {
        revision: u64,
        events: Vec<GameEvent>,
        view: Box<PlayerView>,
    },
    /// Result of the sender's command. No `error` means it was applied.
    Reply {
        seq: u64,
        error: Option<String>,
    },
    Pong,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum RoomStage {
    Lobby,
    Match,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct RoomView {
    pub name: String,
    pub max_players: u8,
    pub has_password: bool,
    pub goals: Goals,
    pub stage: RoomStage,
    pub host: Option<PlayerId>,
    pub members: Vec<MemberView>,
    pub pause: Option<PauseView>,
    /// Players away for long enough to be voted out.
    pub removal_votes: Vec<RemovalVoteView>,
    /// Present while the table may end the turn of somebody who does not decide.
    pub skip_vote: Option<SkipVoteView>,
}

/// Most of the others have to agree. Whoever lost the connection does not count.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct SkipVoteView {
    pub player: PlayerId,
    pub voted: Vec<PlayerId>,
    pub needed: u8,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct RemovalVoteView {
    pub player: PlayerId,
    pub votes: u8,
    pub needed: u8,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct MemberView {
    pub id: PlayerId,
    pub name: String,
    pub character: u8,
    pub ready: bool,
    pub connected: bool,
    /// How long this person has been away.
    pub absent_ms: Option<u64>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PauseView {
    pub waiting_for: PlayerId,
    pub remaining_ms: u64,
}

/// Static data, sent once per match and again when someone returns.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct MatchStart {
    pub board: Board,
    /// Board space of each property, indexed by `PropertyId`.
    pub property_spaces: Vec<usize>,
    /// How the bank decides, so that nobody has to guess.
    pub credit: CreditRules,
    /// What the bank pays to whoever goes past the start.
    pub salary: Money,
    pub revision: u64,
    /// Holiday whose cards are in the decks.
    pub season: Option<String>,
    pub view: PlayerView,
}

#[cfg(test)]
mod tests {
    use super::*;

    fn parse(json: &str) -> Result<ClientMessage, serde_json::Error> {
        serde_json::from_str(json)
    }

    #[test]
    fn hostile_messages_do_not_parse() {
        let offer = |cash: &str| {
            format!(
                r#"{{"type":"command","seq":1,"command":{{"kind":"play","command":{{
                "action":"publish_offer","owner":1,"terms":{{
                "gives":{{"cash":{cash},"properties":[]}},
                "receives":{{"cash":0,"properties":[2]}}}}}}}}}}"#
            )
        };
        assert!(parse(&offer("100")).is_ok());
        for cash in ["-100", "1.5", "9223372036854775807", "\"100\"", "1e400"] {
            assert!(parse(&offer(cash)).is_err(), "accepted cash {cash}");
        }
        // Serde drops extra fields of variants without data, where they cannot mean anything.
        // Everywhere else an unknown field is a refusal, never a silent guess.
        let ready = |extra: &str| {
            format!(
                r#"{{"type":"command","seq":1,"command":{{"kind":"set_ready","ready":true{extra}}}}}"#
            )
        };
        assert!(parse(&ready("")).is_ok());
        assert!(parse(&ready(r#","player":2"#)).is_err());
        assert!(parse(r#"{"type":"command","seq":-1,"command":{"kind":"leave"}}"#).is_err());
        assert!(parse(r#"{"type":"command","seq":1,"command":{"kind":"set_cash"}}"#).is_err());
        assert!(parse(&"[".repeat(10_000)).is_err());
    }
}
