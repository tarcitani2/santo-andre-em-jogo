//! Room behaviour over virtual time. Nothing here sleeps.

#![allow(clippy::expect_used, clippy::panic, clippy::unwrap_used)]

use std::collections::BTreeMap;

use sa_contracts::{Bundle, Terms};
use sa_domain::{Money, PlayerId, PropertyId};
use sa_gameplay::{Content, GameCommand, GameEvent, Goals, Phase, PlayerView, TableChange};
use sa_protocol::{
    DevStep, Entry, RemovalVoteView, RoomCommand, RoomError, RoomStage, RoomView, ServerMessage,
};
use sa_server::config::ServerConfig;
use sa_server::room::{LinkId, Output, Room};

const HOST: LinkId = LinkId(1);
const GUEST: LinkId = LinkId(2);

struct Table {
    room: Room,
    inbox: BTreeMap<u64, Vec<ServerMessage>>,
    hung_up: Vec<LinkId>,
    shutdown: bool,
    seq: u64,
}

impl Table {
    fn new(config: ServerConfig, content: Content) -> Self {
        Self::seeded(config, content, 1_000)
    }

    fn seeded(config: ServerConfig, content: Content, mut counter: u64) -> Self {
        // Multiples of every size of table: the draw always gives the turn to the first seat.
        Self::drawing(config, content, move || {
            counter += 1;
            counter * 840
        })
    }

    fn drawing(
        config: ServerConfig,
        content: Content,
        entropy: impl FnMut() -> u64 + Send + 'static,
    ) -> Self {
        let room = Room::new(config, content, Box::new(entropy));
        Self {
            room,
            inbox: BTreeMap::new(),
            hung_up: Vec::new(),
            shutdown: false,
            seq: 0,
        }
    }

    fn open() -> Self {
        Self::new(ServerConfig::default(), Content::embedded().unwrap())
    }

    /// Two seated players in a running match.
    fn in_match(content: Content) -> Self {
        Self::in_seeded_match(content, 1_000)
    }

    fn in_seeded_match(content: Content, seed: u64) -> Self {
        let mut table = Self::seeded(ServerConfig::default(), content, seed);
        table.join(HOST, "Ana").unwrap();
        table.join(GUEST, "Bia").unwrap();
        table
            .send(GUEST, RoomCommand::SetReady { ready: true }, 0)
            .unwrap();
        table.send(HOST, RoomCommand::StartMatch, 0).unwrap();
        table
    }

    fn enter(&mut self, link: LinkId, entry: Entry, now: u64) -> Result<PlayerId, RoomError> {
        let result = self.room.enter(link, entry, now);
        self.collect();
        result
    }

    fn join(&mut self, link: LinkId, name: &str) -> Result<PlayerId, RoomError> {
        self.enter(
            link,
            Entry::Join {
                name: name.into(),
                password: None,
                host_token: None,
                character: None,
            },
            0,
        )
    }

    fn resume(&mut self, link: LinkId, token: &str, now: u64) -> Result<PlayerId, RoomError> {
        self.enter(
            link,
            Entry::Resume {
                session_token: token.into(),
            },
            now,
        )
    }

    fn send(&mut self, link: LinkId, command: RoomCommand, now: u64) -> Result<(), String> {
        self.seq += 1;
        self.send_as(link, self.seq, command, now)
    }

    fn send_as(
        &mut self,
        link: LinkId,
        seq: u64,
        command: RoomCommand,
        now: u64,
    ) -> Result<(), String> {
        self.room.command(link, seq, command, now);
        self.collect();
        match self.inbox[&link.0].last() {
            Some(ServerMessage::Reply {
                seq: answered,
                error,
            }) if *answered == seq => error.clone().map_or(Ok(()), Err),
            other => panic!("expected a reply, got {other:?}"),
        }
    }

    fn play(&mut self, link: LinkId, command: GameCommand, now: u64) -> Result<(), String> {
        let command = Box::new(command);
        self.send(link, RoomCommand::Play { command }, now)
    }

    /// Runs every due deadline up to `until`, exactly as the network loop would.
    fn run_until(&mut self, mut now: u64, until: u64) {
        while let Some(next) = self.room.next_deadline(now).filter(|&at| at <= until) {
            now = next.max(now);
            self.room.tick(now);
            self.collect();
            if self.shutdown {
                return;
            }
        }
        self.room.tick(until);
        self.collect();
    }

    /// Both players buy everything until `owner` has a street. Returns it and the time.
    fn buy_until_owned_by(&mut self, owner: PlayerId) -> (PropertyId, u64) {
        for now in 1.. {
            let view = self.view(HOST).clone();
            let mut owners = view.properties.iter().map(|it| it.owner);
            if let Some(index) = owners.position(|it| it == Some(owner)) {
                return (PropertyId(index as u8), now);
            }
            let link = if view.turn == PlayerId(0) {
                HOST
            } else {
                GUEST
            };
            let command = next_move(self.view(link), GameCommand::BuyProperty);
            self.play(link, command, now).unwrap();
        }
        unreachable!()
    }

    fn drop_link(&mut self, link: LinkId, now: u64) {
        self.room.disconnected(link, now);
        self.collect();
    }

    fn collect(&mut self) {
        while let Some(output) = self.room.next_output() {
            match output {
                Output::Send(link, message) => {
                    self.inbox.entry(link.0).or_default().push(*message);
                }
                Output::Hangup(link, _) => self.hung_up.push(link),
                Output::Shutdown => self.shutdown = true,
            }
        }
    }

    fn welcome(&self, link: LinkId) -> (PlayerId, String, u64, Option<PlayerView>) {
        let found = self.inbox[&link.0]
            .iter()
            .rev()
            .find_map(|message| match message {
                ServerMessage::Welcome {
                    me,
                    session_token,
                    last_seq,
                    current_match,
                    ..
                } => {
                    let view = current_match.as_ref().map(|start| start.view.clone());
                    Some((*me, session_token.clone(), *last_seq, view))
                }
                _ => None,
            });
        found.expect("no welcome")
    }

    fn room_view(&self, link: LinkId) -> &RoomView {
        let found = self.inbox[&link.0]
            .iter()
            .rev()
            .find_map(|message| match message {
                ServerMessage::RoomChanged { room } => Some(room),
                _ => None,
            });
        found.expect("no room view")
    }

    fn view(&self, link: LinkId) -> &PlayerView {
        let found = self.inbox[&link.0]
            .iter()
            .rev()
            .find_map(|message| match message {
                ServerMessage::MatchUpdated { view, .. } => Some(view.as_ref()),
                ServerMessage::MatchStarted { start } => Some(&start.view),
                _ => None,
            });
        found.expect("no match view")
    }

    fn events(&self, link: LinkId) -> Vec<GameEvent> {
        let updates = self.inbox[&link.0]
            .iter()
            .filter_map(|message| match message {
                ServerMessage::MatchUpdated { events, .. } => Some(events.clone()),
                _ => None,
            });
        updates.flatten().collect()
    }
}

/// What someone in turn does without thinking. Debts end in payment or bankruptcy.
fn next_move(view: &PlayerView, at_free_street: GameCommand) -> GameCommand {
    match view.phase {
        Phase::AwaitingRoll | Phase::AwaitingFare { .. } => GameCommand::RollDice,
        Phase::AwaitingPurchase { .. } => at_free_street,
        Phase::AwaitingPayment { debt } if view.my_cash >= debt.amount => GameCommand::PayDebt,
        Phase::AwaitingPayment { .. } => GameCommand::DeclareBankruptcy,
        Phase::AwaitingDiscard => GameCommand::DiscardCard {
            card: view.my_cards[0].id,
        },
        Phase::AwaitingEndTurn | Phase::Finished { .. } => GameCommand::EndTurn,
    }
}

/// Asks for a street and gives nothing. A legal proposal, if an ambitious one.
fn asking_for(street: PropertyId) -> Terms {
    Terms {
        gives: Bundle::default(),
        receives: Bundle {
            properties: [street].into_iter().collect(),
            ..Bundle::default()
        },
    }
}

fn poor_content() -> Content {
    let mut content = Content::embedded().unwrap();
    content.rules.starting_cash = Money::from_cents(100).unwrap();
    content.rules.salary = Money::ZERO;
    content
}

#[test]
fn t01_two_to_eight_players() {
    let mut table = Table::open();
    table.join(HOST, "Ana").unwrap();
    assert_eq!(
        table.send(HOST, RoomCommand::StartMatch, 0),
        Err("not_enough_players".to_string())
    );
    for (index, name) in ["Bia", "Caio", "Davi", "Eva", "Fábio", "Gil", "Hugo"]
        .iter()
        .enumerate()
    {
        table.join(LinkId(10 + index as u64), name).unwrap();
    }
    assert_eq!(table.join(LinkId(99), "Iara"), Err(RoomError::RoomFull));
}

#[test]
fn entry_checks_password_name_and_host_token() {
    let config = ServerConfig {
        password: Some("abacaxi".into()),
        host_token: Some("segredo".into()),
        ..ServerConfig::default()
    };
    let mut table = Table::new(config, Content::embedded().unwrap());
    let entry = |name: &str, password: Option<&str>, token: Option<&str>| Entry::Join {
        name: name.into(),
        password: password.map(Into::into),
        host_token: token.map(Into::into),
        character: None,
    };
    let wrong = Err(RoomError::WrongPassword);
    assert_eq!(table.enter(GUEST, entry("Bia", None, None), 0), wrong);
    assert_eq!(
        table.enter(GUEST, entry("Bia", Some("errada"), Some("chute")), 0),
        wrong
    );
    // A guest who arrives first does not become the host.
    table
        .enter(GUEST, entry("Bia", Some("abacaxi"), None), 0)
        .unwrap();
    assert_eq!(table.room_view(GUEST).host, None);
    let host = table
        .enter(HOST, entry("Ana", None, Some("segredo")), 0)
        .unwrap();
    assert_eq!(table.room_view(GUEST).host, Some(host));
    let taken = table.enter(LinkId(3), entry("bIA", Some("abacaxi"), None), 0);
    assert_eq!(taken, Err(RoomError::NameTaken));
    assert!(table.room_view(GUEST).has_password);
}

#[test]
fn a_standalone_server_asks_everyone_for_the_password() {
    let config = ServerConfig {
        password: Some("abacaxi".into()),
        ..ServerConfig::default()
    };
    let mut table = Table::new(config, Content::embedded().unwrap());
    let entry = |password: Option<&str>| Entry::Join {
        name: "Ana".into(),
        password: password.map(Into::into),
        host_token: None,
        character: None,
    };
    // Even the first to arrive, who would become the host.
    let refused = table.enter(HOST, entry(None), 0);
    assert_eq!(refused, Err(RoomError::WrongPassword));
    let me = table.enter(HOST, entry(Some("abacaxi")), 0).unwrap();
    assert_eq!(table.room_view(HOST).host, Some(me));
}

/// A room opened by the game: Ana owns it and Bia is a guest.
fn managed_table(content: Content) -> Table {
    let config = ServerConfig {
        host_token: Some("segredo".into()),
        ..ServerConfig::default()
    };
    let mut table = Table::new(config, content);
    let owner = Entry::Join {
        name: "Ana".into(),
        password: None,
        host_token: Some("segredo".into()),
        character: None,
    };
    table.enter(HOST, owner, 0).unwrap();
    table.join(GUEST, "Bia").unwrap();
    let ready = RoomCommand::SetReady { ready: true };
    table.send(GUEST, ready, 0).unwrap();
    table
}

#[test]
fn the_owner_of_a_managed_room_can_drop_and_return_to_the_lobby() {
    let mut table = managed_table(Content::embedded().unwrap());
    let (me, token, _, _) = table.welcome(HOST);
    table.drop_link(HOST, 1_000);
    let member = &table.room_view(GUEST).members[0];
    assert!(!member.connected && member.name == "Ana");
    table.resume(LinkId(9), &token, 5_000).unwrap();
    assert_eq!(table.room_view(GUEST).host, Some(me));
    table
        .send(LinkId(9), RoomCommand::StartMatch, 6_000)
        .unwrap();
}

#[test]
fn the_owner_of_a_managed_room_keeps_the_seat_when_the_match_ends_without_them() {
    let mut table = managed_table(poor_content());
    table.send(HOST, RoomCommand::StartMatch, 0).unwrap();
    let (me, token, _, _) = table.welcome(HOST);
    table.drop_link(HOST, 0);
    let mut now = 0;
    while table.room_view(GUEST).stage == RoomStage::Match {
        now += 500;
        table.run_until(now - 500, now);
        if table.room_view(GUEST).stage != RoomStage::Match {
            break;
        }
        assert!(now < 3_600_000, "the match never ended");
        let view = table.view(GUEST).clone();
        if view.turn == PlayerId(1) && table.room_view(GUEST).pause.is_none() {
            let command = next_move(&view, GameCommand::DeclinePurchase);
            table.play(GUEST, command, now).unwrap();
        }
    }
    assert_eq!(table.resume(LinkId(9), &token, now), Ok(me));
    assert_eq!(table.room_view(GUEST).host, Some(me));
}

#[test]
fn only_the_host_starts_and_only_when_everyone_is_ready() {
    let mut table = Table::open();
    table.join(HOST, "Ana").unwrap();
    table.join(GUEST, "Bia").unwrap();
    assert_eq!(
        table.send(GUEST, RoomCommand::StartMatch, 0),
        Err("host_only".to_string())
    );
    assert_eq!(
        table.send(GUEST, RoomCommand::CloseRoom, 0),
        Err("host_only".to_string())
    );
    assert_eq!(
        table.send(HOST, RoomCommand::StartMatch, 0),
        Err("not_ready".to_string())
    );
    table
        .send(GUEST, RoomCommand::SetReady { ready: true }, 0)
        .unwrap();
    table.send(HOST, RoomCommand::StartMatch, 0).unwrap();
    assert_eq!(table.room_view(GUEST).stage, RoomStage::Match);
}

#[test]
fn chance_says_who_starts_and_the_table_follows() {
    let mut starts = [0; 3];
    for seed in 0..60_u64 {
        let mut counter = seed;
        let entropy = move || {
            counter += 1;
            counter
        };
        let mut table = Table::drawing(
            ServerConfig::default(),
            Content::embedded().unwrap(),
            entropy,
        );
        let links = [HOST, GUEST, LinkId(3)];
        for (link, name) in links.into_iter().zip(["Ana", "Bia", "Caio"]) {
            table.join(link, name).unwrap();
            table
                .send(link, RoomCommand::SetReady { ready: true }, 0)
                .unwrap();
        }
        table.send(HOST, RoomCommand::StartMatch, 0).unwrap();
        let view = table.view(GUEST);
        let order: Vec<u8> = view.players.iter().map(|it| it.id.0).collect();
        let first = view.turn.0;
        assert_eq!(order, [first, (first + 1) % 3, (first + 2) % 3]);
        assert_eq!(table.view(HOST).turn, view.turn, "everybody sees the same");
        starts[usize::from(first)] += 1;
    }
    assert_eq!(
        starts, [20; 3],
        "nobody has an advantage, not even the host"
    );
}

#[test]
fn somebody_may_arrive_in_the_middle_of_the_match() {
    let config = ServerConfig {
        max_players: 3,
        ..ServerConfig::default()
    };
    let mut table = Table::new(config, Content::embedded().unwrap());
    table.join(HOST, "Ana").unwrap();
    table.join(GUEST, "Bia").unwrap();
    table
        .send(GUEST, RoomCommand::SetReady { ready: true }, 0)
        .unwrap();
    table.send(HOST, RoomCommand::StartMatch, 0).unwrap();

    let late = LinkId(3);
    assert_eq!(table.join(late, "Caio"), Ok(PlayerId(2)));
    let joined = GameEvent::PlayerJoined {
        player: PlayerId(2),
    };
    assert!(table.events(HOST).contains(&joined));
    assert_eq!(table.room_view(HOST).members.len(), 3);
    assert_eq!(table.view(HOST).players.len(), 3);
    let view = table.welcome(late).3.unwrap();
    let start = Content::embedded().unwrap().rules.starting_cash;
    assert_eq!((view.me, view.my_cash), (PlayerId(2), start));
    assert_eq!(table.join(LinkId(4), "Davi"), Err(RoomError::RoomFull));

    // The turn gets to them after everybody who was already playing.
    for link in [HOST, GUEST] {
        let me = table.view(link).me;
        while table.view(link).turn == me {
            let command = next_move(table.view(link), GameCommand::DeclinePurchase);
            table.play(link, command, 1).unwrap();
        }
    }
    assert_eq!(table.view(HOST).turn, PlayerId(2));
}

#[test]
fn every_character_has_one_owner() {
    let mut table = Table::open();
    let entry = |name: &str, character| Entry::Join {
        name: name.into(),
        password: None,
        host_token: None,
        character,
    };
    table.enter(HOST, entry("Ana", Some(4)), 0).unwrap();
    // Bia wanted the same one and Caio one that does not exist.
    table.enter(GUEST, entry("Bia", Some(4)), 0).unwrap();
    table.enter(LinkId(3), entry("Caio", Some(99)), 0).unwrap();
    let chosen: Vec<u8> = table
        .room_view(HOST)
        .members
        .iter()
        .map(|it| it.character)
        .collect();
    assert_eq!(chosen, [4, 0, 1]);

    let pick = |character| RoomCommand::SetCharacter { character };
    for refused in [4, 1, sa_protocol::CHARACTER_COUNT, 200] {
        let answer = table.send(GUEST, pick(refused), 0);
        assert_eq!(
            answer,
            Err("character_unavailable".to_string()),
            "{refused}"
        );
    }
    table.send(GUEST, pick(5), 0).unwrap();
    table.send(GUEST, pick(5), 0).unwrap();
    assert_eq!(table.room_view(HOST).members[1].character, 5);
}

/// Four people in a match. Links 1 to 4 are seats 0 to 3.
fn crowded_match() -> Table {
    let mut table = Table::open();
    for (link, name) in (1..).map(LinkId).zip(["Ana", "Bia", "Caio", "Davi"]) {
        table.join(link, name).unwrap();
        let ready = RoomCommand::SetReady { ready: true };
        table.send(link, ready, 0).unwrap();
    }
    table.send(HOST, RoomCommand::StartMatch, 0).unwrap();
    table
}

#[test]
fn most_of_the_connected_people_can_remove_someone_after_five_minutes() {
    let mut table = crowded_match();
    let caio = PlayerId(2);
    let vote = |remove| RoomCommand::VoteRemoval {
        player: caio,
        remove,
    };
    let refused = |code: &str| Err(code.to_string());
    assert_eq!(table.send(HOST, vote(true), 0), refused("cannot_vote"));
    table.drop_link(LinkId(3), 1_000);
    assert_eq!(
        table.send(HOST, vote(true), 300_999),
        refused("vote_too_early")
    );
    assert!(table.room_view(HOST).removal_votes.is_empty());

    let now = 301_000;
    table.send(HOST, vote(true), now).unwrap();
    let room = table.room_view(GUEST);
    let open = RemovalVoteView {
        player: caio,
        votes: 1,
        needed: 2,
    };
    assert_eq!(room.removal_votes, [open]);
    assert_eq!(room.members[2].absent_ms, Some(300_000));
    // Changing one's mind and repeating a vote do not count twice.
    table.send(HOST, vote(false), now).unwrap();
    assert_eq!(table.room_view(GUEST).removal_votes[0].votes, 0);
    table.send(HOST, vote(true), now).unwrap();
    table.send(HOST, vote(true), now).unwrap();
    assert_eq!(table.room_view(GUEST).removal_votes[0].votes, 1);

    table.send(GUEST, vote(true), now).unwrap();
    let removed = GameEvent::PlayerRemoved { player: caio };
    assert!(table.events(HOST).contains(&removed));
    assert!(table.view(HOST).players[2].removed);
    assert!(table.room_view(HOST).removal_votes.is_empty());
    assert_eq!(table.send(HOST, vote(true), now), refused("cannot_vote"));
}

#[test]
fn votes_expire_when_the_person_returns_and_weigh_more_when_others_leave() {
    let mut table = crowded_match();
    let caio = PlayerId(2);
    let vote = RoomCommand::VoteRemoval {
        player: caio,
        remove: true,
    };
    let (_, token, _, _) = table.welcome(LinkId(3));
    table.drop_link(LinkId(3), 0);
    table.send(HOST, vote.clone(), 300_000).unwrap();
    table.resume(LinkId(9), &token, 300_001).unwrap();
    assert!(table.room_view(HOST).removal_votes.is_empty());
    table.drop_link(LinkId(9), 300_002);
    assert_eq!(
        table.send(HOST, vote.clone(), 300_003),
        Err("vote_too_early".to_string()),
        "the five minutes start again"
    );

    // One vote in three is not enough. When Bia and Davi leave, it is the only one here.
    let now = 600_002;
    table.send(HOST, vote, now).unwrap();
    assert!(!table.view(HOST).players[2].removed);
    table.drop_link(GUEST, now);
    assert!(!table.view(HOST).players[2].removed);
    table.drop_link(LinkId(4), now);
    assert!(table.view(HOST).players[2].removed);
}

#[test]
fn t06_a_repeated_command_runs_once_and_gets_the_same_answer() {
    let mut table = Table::in_match(Content::embedded().unwrap());
    let roll = RoomCommand::Play {
        command: Box::new(GameCommand::RollDice),
    };
    table.send_as(HOST, 50, roll.clone(), 10).unwrap();
    let rolls = |table: &Table| {
        let events = table.events(HOST);
        events
            .iter()
            .filter(|event| matches!(event, GameEvent::DiceRolled { .. }))
            .count()
    };
    assert_eq!(rolls(&table), 1);
    table.send_as(HOST, 50, roll.clone(), 20).unwrap();
    assert_eq!(rolls(&table), 1);
    // The same intention with a new number is judged again, by the rules.
    assert_eq!(
        table.send_as(HOST, 51, roll.clone(), 30),
        Err("wrong_phase".to_string())
    );
    assert_eq!(
        table.send_as(HOST, 51, roll.clone(), 40),
        Err("wrong_phase".to_string())
    );
    assert_eq!(
        table.send_as(HOST, 7, roll, 50),
        Err("stale_command".to_string())
    );
}

#[test]
fn t11_the_same_person_returns_at_40_90_and_400_seconds() {
    for seconds in [40, 90, 400] {
        let mut table = Table::in_match(Content::embedded().unwrap());
        table.play(HOST, GameCommand::RollDice, 1_000).unwrap();
        let (me, token, _, _) = table.welcome(GUEST);
        table.drop_link(GUEST, 2_000);
        let back = 2_000 + seconds * 1_000;
        table.run_until(2_000, back);
        assert_eq!(
            table.resume(LinkId(9), "outra", back),
            Err(RoomError::UnknownSession)
        );
        assert_eq!(table.resume(LinkId(9), &token, back), Ok(me));
        let (seat, _, last_seq, view) = table.welcome(LinkId(9));
        assert_eq!(
            (seat, last_seq),
            (me, 1),
            "the seat and its numbering survive"
        );
        assert_eq!(view.unwrap().me, me);
        assert_eq!(
            table.room_view(HOST).members.len(),
            2,
            "no extra seat is used"
        );
        assert_eq!(table.room_view(HOST).pause, None);
    }
}

#[test]
fn a_drop_pauses_for_60_seconds_in_total_and_then_the_autopilot_plays() {
    let mut table = Table::in_match(Content::embedded().unwrap());
    let (_, token, _, _) = table.welcome(HOST);
    // First drop, during the host's own turn: 45 of the 60 seconds.
    table.drop_link(HOST, 0);
    assert_eq!(
        table.room_view(GUEST).pause.as_ref().unwrap().remaining_ms,
        60_000
    );
    assert_eq!(
        table.play(GUEST, GameCommand::RollDice, 10),
        Err("match_paused".to_string())
    );
    table.run_until(0, 45_000);
    assert!(table.events(GUEST).is_empty());
    table.resume(LinkId(9), &token, 45_000).unwrap();
    // The second drop only has the remaining 15 seconds.
    table.drop_link(LinkId(9), 50_000);
    assert_eq!(
        table.room_view(GUEST).pause.as_ref().unwrap().remaining_ms,
        15_000
    );
    table.run_until(50_000, 64_999);
    assert!(table.events(GUEST).is_empty());
    table.run_until(64_999, 75_000);
    let events = table.events(GUEST);
    assert!(matches!(
        events[0],
        GameEvent::DiceRolled {
            player: PlayerId(0),
            ..
        }
    ));
    assert_eq!(
        table.view(GUEST).turn,
        PlayerId(1),
        "the autopilot passed the turn"
    );
    assert!(
        !events
            .iter()
            .any(|event| matches!(event, GameEvent::PropertyBought { .. }))
    );
}

#[test]
fn the_host_chooses_the_goals_and_everyone_confirms_again() {
    let mut table = Table::open();
    table.join(HOST, "Ana").unwrap();
    table.join(GUEST, "Bia").unwrap();
    let ready = RoomCommand::SetReady { ready: true };
    table.send(GUEST, ready.clone(), 0).unwrap();
    let goals = Goals {
        time_limit_ms: Some(5 * 60_000),
        ..Goals::default()
    };
    let choose = |goals| RoomCommand::SetGoals { goals };
    assert_eq!(
        table.send(GUEST, choose(goals), 0),
        Err("host_only".to_string())
    );
    let impossible = Goals {
        neighborhoods: Some(9),
        ..goals
    };
    assert_eq!(
        table.send(HOST, choose(impossible), 0),
        Err("invalid_goals".to_string())
    );
    assert!(
        table.room_view(GUEST).members[1].ready,
        "a refusal changes nothing"
    );
    table.send(HOST, choose(goals), 0).unwrap();
    assert_eq!(table.room_view(GUEST).goals, goals);
    assert!(!table.room_view(GUEST).members[1].ready);

    table.send(GUEST, ready, 0).unwrap();
    table.send(HOST, RoomCommand::StartMatch, 0).unwrap();
    assert_eq!(
        table.send(HOST, choose(Goals::default()), 0),
        Err("match_in_progress".to_string())
    );
    // A pause of 30 seconds postpones the end by 30 seconds.
    let (_, token, _, _) = table.welcome(GUEST);
    table.drop_link(GUEST, 100_000);
    table.run_until(100_000, 130_000);
    table.resume(LinkId(9), &token, 130_000).unwrap();
    let finished = |table: &Table| {
        let events = table.events(HOST);
        events.iter().any(|event| {
            matches!(event, GameEvent::MatchFinished { standings, .. } if standings.len() == 2)
        })
    };
    table.run_until(130_000, 329_999);
    assert!(!finished(&table));
    table.run_until(329_999, 330_000);
    assert!(finished(&table));
    assert_eq!(table.room_view(HOST).stage, RoomStage::Lobby);
    assert_eq!(
        table.room_view(HOST).goals,
        goals,
        "kept for the next match"
    );
}

#[test]
fn time_with_nobody_connected_does_not_count_against_anyone() {
    let mut table = managed_table(Content::embedded().unwrap());
    table.send(HOST, RoomCommand::StartMatch, 0).unwrap();
    let (_, guest_token, _, _) = table.welcome(GUEST);
    // The virtual network falls for twenty minutes. The host drops ten seconds earlier.
    table.drop_link(HOST, 0);
    table.drop_link(GUEST, 10_000);
    let back = 1_210_000;
    table.run_until(10_000, back);
    assert!(!table.shutdown, "the match waits for the host's game");
    table.resume(LinkId(9), &guest_token, back).unwrap();
    let pause = table.room_view(LinkId(9)).pause.clone().unwrap();
    assert_eq!(pause.waiting_for, PlayerId(0));
    assert_eq!(pause.remaining_ms, 50_000);
    table.run_until(back, back + 49_999);
    assert!(table.events(LinkId(9)).is_empty());
    table.run_until(back + 49_999, back + 52_000);
    assert!(
        !table.events(LinkId(9)).is_empty(),
        "then the autopilot plays"
    );
}

#[test]
fn an_event_at_the_end_of_a_pause_does_not_lose_the_wake_up() {
    let mut table = Table::in_match(Content::embedded().unwrap());
    table.drop_link(HOST, 0);
    assert_eq!(table.room.next_deadline(10), Some(60_000));
    // The network loop asks again a little late, without having ticked.
    let late = 60_005;
    assert_eq!(table.room.next_deadline(late), Some(late));
    table.room.tick(late);
    table.collect();
    assert_eq!(table.room_view(GUEST).pause, None);
    assert!(table.room.next_deadline(late).unwrap() > late);
}

#[test]
fn other_players_cannot_hold_the_autopilot() {
    let mut table = Table::in_match(Content::embedded().unwrap());
    let (street, start) = table.buy_until_owned_by(PlayerId(0));
    assert_eq!(table.view(GUEST).turn, PlayerId(0));
    table.drop_link(HOST, start);
    let resumed = start + 60_000;
    table.run_until(start, resumed);

    // The guest keeps publishing and withdrawing faster than the autopilot's pace.
    let mut now = resumed;
    while table.view(GUEST).turn == PlayerId(0) {
        now += 500;
        assert!(now < resumed + 3_000, "the absent player's turn is stuck");
        let command = match table.view(GUEST).negotiations.first() {
            Some(open) => GameCommand::CloseOffer {
                negotiation: open.id,
            },
            None => GameCommand::PublishOffer {
                owner: PlayerId(0),
                terms: asking_for(street),
            },
        };
        // Some are refused, because an offer stands for a lap. Refused or not, they hold nothing.
        let _ = table.play(GUEST, command, now);
    }
}

#[test]
fn a_pause_freezes_the_intervention_window() {
    let mut table = Table::in_match(Content::embedded().unwrap());
    let (street, now) = table.buy_until_owned_by(PlayerId(1));
    let publish = GameCommand::PublishOffer {
        owner: PlayerId(1),
        terms: asking_for(street),
    };
    table.play(HOST, publish, now).unwrap();
    let negotiation = table.view(HOST).negotiations[0].id;
    table
        .play(
            GUEST,
            GameCommand::AcceptOffer {
                negotiation,
                version: 1,
            },
            now,
        )
        .unwrap();

    let (_, token, _, _) = table.welcome(GUEST);
    let closed = |table: &Table| {
        table
            .events(HOST)
            .iter()
            .any(|event| matches!(event, GameEvent::DealClosed { .. }))
    };
    // Four seconds pass, the guest is away for thirty, and sixteen more seconds are needed.
    table.drop_link(GUEST, now + 4_000);
    table.run_until(now + 4_000, now + 34_000);
    assert!(!closed(&table));
    table.resume(LinkId(9), &token, now + 34_000).unwrap();
    table.run_until(now + 34_000, now + 49_999);
    assert!(!closed(&table));
    table.run_until(now + 49_999, now + 50_000);
    assert!(closed(&table));
}

#[test]
fn most_of_the_others_may_skip_who_takes_more_than_three_minutes() {
    let mut table = Table::open();
    table.join(HOST, "Ana").unwrap();
    table.join(GUEST, "Bia").unwrap();
    let (third, fourth) = (LinkId(3), LinkId(4));
    table.join(third, "Caio").unwrap();
    table.join(fourth, "Davi").unwrap();
    for link in [GUEST, third, fourth] {
        table
            .send(link, RoomCommand::SetReady { ready: true }, 0)
            .unwrap();
    }
    table.send(HOST, RoomCommand::StartMatch, 0).unwrap();
    let vote = RoomCommand::VoteSkip { skip: true };
    let early = table.send(GUEST, vote.clone(), 179_999);
    assert_eq!(early, Err("vote_too_early".into()));
    assert_eq!(table.room_view(GUEST).skip_vote, None);

    // The room hears about it on time even if nobody touches anything.
    table.run_until(179_999, 180_000);
    let open = table.room_view(GUEST).skip_vote.clone().unwrap();
    assert_eq!((open.player, open.needed), (PlayerId(0), 2));
    let own = table.send(HOST, vote.clone(), 180_001);
    assert_eq!(own, Err("cannot_vote".into()));
    table.send(GUEST, vote.clone(), 180_002).unwrap();
    assert_eq!(
        table.view(HOST).turn,
        PlayerId(0),
        "one of three is not the majority"
    );
    assert_eq!(
        table.room_view(HOST).skip_vote.clone().unwrap().voted,
        [PlayerId(1)]
    );
    table.send(third, vote, 180_003).unwrap();
    assert_eq!(table.view(HOST).turn, PlayerId(1));
    assert_eq!(table.room_view(HOST).skip_vote, None);
    assert!(table.events(HOST).contains(&GameEvent::TurnSkipped {
        player: PlayerId(0)
    }));
}

#[test]
fn asking_for_installments_does_not_renew_the_time_to_decide() {
    let mut table = dev_table();
    let change = |change| DevStep::Arrange { change };
    let company = PropertyId(27);
    let steps = vec![
        change(TableChange::Owner {
            property: company,
            owner: Some(PlayerId(1)),
        }),
        change(TableChange::Cash {
            player: PlayerId(0),
            amount: Money::ZERO,
        }),
        change(TableChange::Land { space: 37 }),
    ];
    dev(&mut table, steps, 0).unwrap();
    assert!(matches!(
        table.view(HOST).phase,
        Phase::AwaitingPayment { .. }
    ));
    let ask = |installments| GameCommand::ProposeInstallments { installments };
    table.play(HOST, ask(2), 60_000).unwrap();
    table.play(HOST, ask(3), 120_000).unwrap();
    table.play(HOST, ask(4), 170_000).unwrap();
    // Three minutes since the debt appeared, and not since the last request.
    assert_eq!(table.room.next_deadline(170_000), Some(180_000));
    assert_eq!(table.view(HOST).my_proposals_left, 2);
}

#[test]
fn everybody_watches_the_christmas_train_without_losing_time() {
    let mut table = dev_table();
    let train = |arrives| DevStep::Arrange {
        change: TableChange::Train { arrives },
    };
    dev(&mut table, vec![train(true)], 1_000).unwrap();
    let left = |table: &Table| table.view(HOST).time_left_ms.unwrap();
    let before = left(&table);
    let early = table.play(HOST, GameCommand::RollDice, 16_999);
    assert_eq!(early, Err("match_paused".into()));
    // When it is over everybody gets the same clock that was there before.
    table.run_until(1_000, 17_000);
    assert_eq!(left(&table), before);
    table.play(HOST, GameCommand::RollDice, 17_001).unwrap();
}

#[test]
fn who_lost_the_connection_does_not_hold_the_vote() {
    let mut table = Table::open();
    table.join(HOST, "Ana").unwrap();
    for (link, name) in [(2, "Bia"), (3, "Caio"), (4, "Davi")] {
        table.join(LinkId(link), name).unwrap();
        table
            .send(LinkId(link), RoomCommand::SetReady { ready: true }, 0)
            .unwrap();
    }
    table.send(HOST, RoomCommand::StartMatch, 0).unwrap();
    // Two drop. After their pauses the match goes on, still waiting for Ana.
    table.drop_link(LinkId(3), 0);
    table.drop_link(LinkId(4), 0);
    table.run_until(0, 240_000);
    let vote = table.room_view(GUEST).skip_vote.clone().unwrap();
    assert_eq!((vote.player, vote.needed), (PlayerId(0), 1));
    table
        .send(GUEST, RoomCommand::VoteSkip { skip: true }, 240_001)
        .unwrap();
    assert_eq!(table.view(HOST).turn, PlayerId(1));
}

#[test]
fn an_insolvent_absent_player_gives_up_only_after_five_minutes() {
    // Everyone starts almost broke, so in some of these matches the absent host fails first.
    let given_up_at: Vec<u64> = (0..40).filter_map(absent_host_bankruptcy).collect();
    assert!(!given_up_at.is_empty());
    assert!(
        given_up_at.iter().all(|&at| at >= 300_000),
        "{given_up_at:?}"
    );
}

/// Plays with an absent host and a guest that only passes. Returns when the host failed.
fn absent_host_bankruptcy(seed: u64) -> Option<u64> {
    let mut table = Table::in_seeded_match(poor_content(), seed * 1_000);
    table.drop_link(HOST, 0);
    for now in (0..400_000).step_by(500) {
        table.run_until(now, now + 500);
        let events = table.events(GUEST);
        if events
            .iter()
            .any(|event| matches!(event, GameEvent::MatchFinished { .. }))
        {
            let host_failed = GameEvent::PlayerBankrupt {
                player: PlayerId(0),
            };
            return events.contains(&host_failed).then_some(now + 500);
        }
        let view = table.view(GUEST).clone();
        if view.turn == PlayerId(1) && table.room_view(GUEST).pause.is_none() {
            let command = next_move(&view, GameCommand::DeclinePurchase);
            table.play(GUEST, command, now + 500).unwrap();
        }
    }
    None
}

#[test]
fn a_new_connection_replaces_the_old_one() {
    let mut table = Table::in_match(Content::embedded().unwrap());
    let (_, token, _, _) = table.welcome(GUEST);
    table.resume(LinkId(9), &token, 100).unwrap();
    assert_eq!(table.hung_up, [GUEST]);
    // The late notice about the old socket must not count as a new absence.
    table.drop_link(GUEST, 200);
    assert_eq!(table.room_view(HOST).pause, None);
    assert!(
        table
            .room_view(HOST)
            .members
            .iter()
            .all(|member| member.connected)
    );
}

fn three_in_match() -> Table {
    let mut table = Table::open();
    table.join(HOST, "Ana").unwrap();
    for (link, name) in [(2, "Bia"), (3, "Caio")] {
        table.join(LinkId(link), name).unwrap();
        let ready = RoomCommand::SetReady { ready: true };
        table.send(LinkId(link), ready, 0).unwrap();
    }
    table.send(HOST, RoomCommand::StartMatch, 0).unwrap();
    table
}

fn is_out(table: &Table, player: u8) -> bool {
    table.view(HOST).players[usize::from(player)].removed
}

#[test]
fn the_host_may_take_somebody_out_of_the_match() {
    let mut table = three_in_match();
    let caio = LinkId(3);
    let kick = |player| RoomCommand::Kick {
        player: PlayerId(player),
    };
    let not_host = table.send(GUEST, kick(2), 1);
    assert_eq!(not_host, Err("host_only".into()));
    assert_eq!(table.send(HOST, kick(0), 2), Err("cannot_kick".into()));

    // Somebody who dropped, and whom everybody is waiting for.
    table.drop_link(caio, 10);
    assert!(table.room_view(HOST).pause.is_some());
    table.send(HOST, kick(2), 20).unwrap();
    assert!(is_out(&table, 2));
    assert_eq!(table.room_view(HOST).pause, None);

    // And somebody who is here. The old session does not open the seat again.
    let (_, token, _, _) = table.welcome(GUEST);
    table.send(HOST, kick(1), 30).unwrap();
    assert!(table.hung_up.contains(&GUEST));
    let back = table.resume(LinkId(9), &token, 40);
    assert_eq!(back, Err(RoomError::UnknownSession));
    let last = table.events(HOST);
    assert!(
        last.iter()
            .any(|it| matches!(it, GameEvent::MatchFinished { .. })),
        "nobody is left to play with"
    );
}

#[test]
fn the_host_may_clear_a_seat_in_the_lobby() {
    let mut table = Table::open();
    table.join(HOST, "Ana").unwrap();
    table.join(GUEST, "Bia").unwrap();
    let kick = RoomCommand::Kick {
        player: PlayerId(1),
    };
    table.send(HOST, kick, 0).unwrap();
    assert_eq!(table.hung_up, [GUEST]);
    assert_eq!(table.room_view(HOST).members.len(), 1);
}

#[test]
fn the_host_may_go_on_without_waiting_and_the_other_may_still_return() {
    let mut table = three_in_match();
    let caio = LinkId(3);
    let (_, token, _, _) = table.welcome(caio);
    table.drop_link(caio, 10);
    assert_eq!(
        table.send(GUEST, RoomCommand::GoOn, 20),
        Err("host_only".into())
    );
    table.send(HOST, RoomCommand::GoOn, 30).unwrap();
    assert_eq!(table.room_view(HOST).pause, None);
    assert!(!is_out(&table, 2));
    table.play(HOST, GameCommand::RollDice, 40).unwrap();
    table.resume(LinkId(9), &token, 50).unwrap();
}

#[test]
fn nobody_waits_for_who_left_on_purpose() {
    let mut table = three_in_match();
    table.room.command(LinkId(3), 99, RoomCommand::Leave, 10);
    table.collect();
    assert_eq!(table.room_view(HOST).pause, None);
    assert!(is_out(&table, 2));
    table.play(HOST, GameCommand::RollDice, 20).unwrap();
}

#[test]
fn leaving_the_lobby_frees_the_seat_and_the_host_role() {
    let mut table = Table::open();
    table.join(HOST, "Ana").unwrap();
    table.join(GUEST, "Bia").unwrap();
    table.room.command(HOST, 1, RoomCommand::Leave, 0);
    table.collect();
    assert_eq!(table.hung_up, [HOST]);
    assert_eq!(table.room_view(GUEST).members.len(), 1);
    assert_eq!(table.room_view(GUEST).host, Some(PlayerId(1)));
    assert_eq!(table.join(LinkId(3), "Ana"), Ok(PlayerId(0)));
}

#[test]
fn an_abandoned_match_ends_and_the_host_can_close_the_room() {
    let mut table = Table::in_match(Content::embedded().unwrap());
    table.drop_link(HOST, 0);
    table.drop_link(GUEST, 5_000);
    table.run_until(5_000, 604_999);
    assert!(!table.shutdown);
    assert!(table.events(HOST).is_empty(), "nobody plays an empty room");
    table.run_until(604_999, 605_000);
    assert!(table.shutdown);

    let mut table = Table::in_match(Content::embedded().unwrap());
    table.send(HOST, RoomCommand::CloseRoom, 0).unwrap();
    assert!(table.shutdown);
}

#[test]
fn t12_nobody_receives_the_secrets_of_others() {
    let mut table = Table::in_match(Content::embedded().unwrap());
    for step in 0..60 {
        let view = table.view(HOST).clone();
        let link = if view.turn == PlayerId(0) {
            HOST
        } else {
            GUEST
        };
        let command = next_move(table.view(link), GameCommand::BuyProperty);
        if table.play(link, command, step).is_err() {
            table
                .play(link, GameCommand::DeclinePurchase, step)
                .unwrap();
        }
    }
    for (mine, theirs) in [(HOST, GUEST), (GUEST, HOST)] {
        let secret = table.welcome(theirs).1;
        let received = serde_json::to_string(&table.inbox[&mine.0]).unwrap();
        assert!(!received.contains(&secret), "a session token leaked");
        for message in &table.inbox[&mine.0] {
            if let ServerMessage::MatchUpdated { view, .. } = message {
                let json = serde_json::to_value(view).unwrap();
                assert_eq!(json["me"], u64::from(table.welcome(mine).0.0));
                let public: Vec<_> = json["players"][0].as_object().unwrap().keys().collect();
                assert_eq!(
                    public,
                    [
                        "bankrupt",
                        "cards",
                        "id",
                        "jailed",
                        "neighborhoods",
                        "next_rent_free",
                        "position",
                        "removed",
                    ]
                );
            }
        }
    }
    for message in &table.inbox[&HOST.0] {
        // The board and the rules go only once. What repeats has to be small.
        let most = match message {
            ServerMessage::MatchStarted { .. } => 20 * 1024,
            _ => 12 * 1024,
        };
        let size = serde_json::to_vec(message).unwrap().len();
        assert!(size < most, "{size} bytes in one message");
    }
}

/// One person in a room of the developer mode, with four seats.
fn dev_table() -> Table {
    let config = ServerConfig {
        dev: true,
        host_token: Some("t".into()),
        ..ServerConfig::default()
    };
    let mut table = Table::new(config, Content::embedded().unwrap());
    let entry = Entry::Join {
        name: "Ana".into(),
        password: None,
        host_token: Some("t".into()),
        character: Some(2),
    };
    table.enter(HOST, entry, 0).unwrap();
    dev(&mut table, vec![DevStep::Restart { players: 4 }], 0).unwrap();
    table
}

fn dev(table: &mut Table, steps: Vec<DevStep>, now: u64) -> Result<(), String> {
    table.send(HOST, RoomCommand::Dev { steps }, now)
}

#[test]
fn an_ordinary_room_refuses_the_developer_mode() {
    let mut table = Table::in_match(Content::embedded().unwrap());
    let before = table.view(HOST).clone();
    let steps = vec![DevStep::Become {
        player: PlayerId(1),
    }];
    let refused = Err("dev_only".into());
    assert_eq!(table.send(HOST, RoomCommand::Dev { steps }, 1), refused);
    assert_eq!(table.view(HOST), &before);
}

#[test]
fn the_developer_mode_never_leaves_this_computer() {
    let config = |bind: &str| ServerConfig {
        dev: true,
        bind: bind.parse().unwrap(),
        ..ServerConfig::default()
    };
    assert!(config("127.0.0.1").validated().is_ok());
    for address in ["0.0.0.0", "10.0.0.8"] {
        assert!(config(address).validated().is_err());
    }
}

#[test]
fn one_person_commands_every_seat() {
    let mut table = dev_table();
    let room = table.room_view(HOST);
    assert_eq!(room.members.len(), 4);
    assert!(room.members.iter().all(|it| it.connected));
    let bia = PlayerId(1);
    dev(&mut table, vec![DevStep::Become { player: bia }], 1).unwrap();
    assert_eq!(table.welcome(HOST).0, bia);
    // The seat is really hers: the ordinary rules say it is not her turn.
    let roll = table.play(HOST, GameCommand::RollDice, 2);
    assert_eq!(roll, Err("not_your_turn".into()));
    let command = Box::new(GameCommand::RollDice);
    let player = PlayerId(0);
    dev(&mut table, vec![DevStep::Play { player, command }], 3).unwrap();
    // Nobody is missing, so nothing pauses and nobody plays alone.
    table.run_until(3, 600_000);
    assert_eq!(table.view(HOST).turn, PlayerId(0));
}

#[test]
fn developer_steps_work_together_or_not_at_all() {
    let mut table = dev_table();
    let bia = PlayerId(1);
    let turn = DevStep::Arrange {
        change: TableChange::Turn { player: bia },
    };
    let wrong = DevStep::Arrange {
        change: TableChange::Land { space: 999 },
    };
    let steps = vec![DevStep::Restart { players: 2 }, turn.clone(), wrong];
    assert_eq!(dev(&mut table, steps, 1), Err("invalid_target".into()));
    assert_eq!(table.room_view(HOST).members.len(), 4);
    dev(&mut table, vec![turn], 2).unwrap();
    assert_eq!(table.view(HOST).turn, bia);
}

#[test]
fn a_finished_developer_match_can_start_again_with_fewer_seats() {
    let mut table = dev_table();
    let last = PlayerId(3);
    dev(&mut table, vec![DevStep::Become { player: last }], 1).unwrap();
    let change = TableChange::Finish { winner: last };
    dev(&mut table, vec![DevStep::Arrange { change }], 2).unwrap();
    assert_eq!(table.room_view(HOST).stage, RoomStage::Lobby);
    dev(&mut table, vec![DevStep::Restart { players: 2 }], 3).unwrap();
    assert_eq!(table.welcome(HOST).0, PlayerId(0));
    assert_eq!(table.room_view(HOST).members.len(), 2);
    assert_eq!(table.room_view(HOST).host, Some(PlayerId(0)));
}

#[test]
fn bots_play_the_other_seats_until_they_are_told_to_stop() {
    let mut table = dev_table();
    let steps = |enabled| {
        let change = TableChange::Turn {
            player: PlayerId(1),
        };
        vec![DevStep::Arrange { change }, DevStep::Bots { enabled }]
    };
    dev(&mut table, steps(true), 0).unwrap();
    table.run_until(0, 60_000);
    // They stop at the seat of the person watching.
    assert_eq!(table.view(HOST).turn, PlayerId(0));
    dev(&mut table, steps(false), 60_000).unwrap();
    table.run_until(60_000, 120_000);
    assert_eq!(table.view(HOST).turn, PlayerId(1));
}

#[test]
fn a_card_is_played_by_its_name() {
    let mut table = dev_table();
    let (bia, mine) = (PlayerId(1), PropertyId(7));
    let owner = Some(PlayerId(0));
    let changes = [
        TableChange::Owner {
            property: mine,
            owner,
        },
        TableChange::Turn { player: bia },
    ];
    let mut steps: Vec<_> = changes.map(|change| DevStep::Arrange { change }).into();
    let card = |player, code: &str| DevStep::UseCard {
        player,
        code: code.into(),
        target_property: Some(mine),
    };
    steps.push(card(bia, "fofoca_no_bairro"));
    dev(&mut table, steps, 1).unwrap();
    assert!(table.view(HOST).attack.is_some());
    dev(&mut table, vec![card(PlayerId(0), "ta_no_papel")], 2).unwrap();
    assert!(table.view(HOST).attack.is_none());
}

fn dev_table_with_guest() -> Table {
    let config = ServerConfig {
        dev: true,
        ..ServerConfig::default()
    };
    let mut table = Table::new(config, Content::embedded().unwrap());
    table.join(HOST, "Ana").unwrap();
    table.join(GUEST, "Bia").unwrap();
    table
        .send(GUEST, RoomCommand::SetReady { ready: true }, 0)
        .unwrap();
    table.send(HOST, RoomCommand::StartMatch, 0).unwrap();
    table
}

#[test]
fn vote_skip_on_broke_debtor_bankrupts_immediately() {
    let mut table = dev_table_with_guest();
    let change = |change| DevStep::Arrange { change };
    let steps = vec![
        change(TableChange::Cash {
            player: PlayerId(0),
            amount: Money::ZERO,
        }),
        change(TableChange::Land { space: 39 }),
    ];
    dev(&mut table, steps, 0).unwrap();
    assert!(matches!(
        table.view(HOST).phase,
        Phase::AwaitingPayment { .. }
    ));

    table.run_until(0, 180_000);
    assert!(table.room_view(GUEST).skip_vote.is_some());
    table
        .send(GUEST, RoomCommand::VoteSkip { skip: true }, 180_001)
        .unwrap();
    assert!(table.events(GUEST).contains(&GameEvent::PlayerBankrupt {
        player: PlayerId(0)
    }));
    assert_eq!(table.room_view(GUEST).stage, RoomStage::Lobby);
}

#[test]
fn vote_skip_on_debtor_with_properties_forces_settlement_and_respects_pause() {
    let mut table = dev_table_with_guest();
    let change = |change| DevStep::Arrange { change };
    let mine = PropertyId(21);
    let steps = vec![
        change(TableChange::Owner {
            property: mine,
            owner: Some(PlayerId(0)),
        }),
        change(TableChange::Cash {
            player: PlayerId(0),
            amount: Money::ZERO,
        }),
        change(TableChange::Land { space: 39 }),
    ];
    dev(&mut table, steps, 0).unwrap();
    assert!(matches!(
        table.view(HOST).phase,
        Phase::AwaitingPayment { .. }
    ));

    table.run_until(0, 180_000);
    table
        .send(GUEST, RoomCommand::VoteSkip { skip: true }, 180_001)
        .unwrap();
    // DebtForced cleared skip_vote and kept the turn on the debtor for 60s.
    assert_eq!(table.room_view(GUEST).skip_vote, None);
    assert_eq!(table.view(HOST).turn, PlayerId(0));
    assert_eq!(table.view(HOST).debt_deadline_ms, Some(60_000));
    assert!(table.events(HOST).iter().any(|event| matches!(
        event,
        GameEvent::DebtForced {
            player: PlayerId(0),
            ..
        }
    )));

    // Dropping pauses the match and freezes the forced-debt deadline.
    table.drop_link(GUEST, 200_000);
    table.run_until(200_000, 260_000);
    assert_eq!(table.view(HOST).turn, PlayerId(0));
    assert_eq!(table.room_view(HOST).stage, RoomStage::Match);

    // After the 60s pause ends, the remaining ~40s of match time expire into bankruptcy.
    table.run_until(260_000, 300_500);
    assert!(table.events(HOST).contains(&GameEvent::PlayerBankrupt {
        player: PlayerId(0)
    }));
    assert_eq!(table.room_view(HOST).stage, RoomStage::Lobby);
}

#[test]
fn forced_debt_can_be_settled_by_selling_and_paying() {
    let mut table = dev_table_with_guest();
    let change = |change| DevStep::Arrange { change };
    let mine = PropertyId(21);
    let steps = vec![
        change(TableChange::Owner {
            property: mine,
            owner: Some(PlayerId(0)),
        }),
        change(TableChange::Cash {
            player: PlayerId(0),
            amount: Money::ZERO,
        }),
        change(TableChange::Land { space: 39 }),
    ];
    dev(&mut table, steps, 0).unwrap();
    table.run_until(0, 180_000);
    table
        .send(GUEST, RoomCommand::VoteSkip { skip: true }, 180_001)
        .unwrap();
    assert_eq!(table.view(HOST).debt_deadline_ms, Some(60_000));

    table
        .play(HOST, GameCommand::SellProperty { property: mine }, 190_000)
        .unwrap();
    table.play(HOST, GameCommand::PayDebt, 190_500).unwrap();
    assert_eq!(table.view(HOST).debt_deadline_ms, None);
    assert_eq!(table.view(HOST).phase, Phase::AwaitingEndTurn);
}
