//! Room behaviour over virtual time. Nothing here sleeps.

#![allow(clippy::expect_used, clippy::panic, clippy::unwrap_used)]

use std::collections::BTreeMap;
use std::sync::Arc;

use sa_contracts::{Bundle, Terms};
use sa_domain::{Money, PlayerId, PropertyId};
use sa_gameplay::{GameCommand, GameEvent, Goals, Phase, PlayerView};
use sa_protocol::{Entry, RoomCommand, RoomError, RoomStage, RoomView, ServerMessage};
use sa_server::config::{Content, ServerConfig};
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
        let entropy = Box::new(move || {
            counter += 1;
            counter
        });
        let room = Room::new(config, content, entropy);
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
            let command = match view.phase {
                Phase::AwaitingRoll => GameCommand::RollDice,
                Phase::AwaitingPurchase { .. } => GameCommand::BuyProperty,
                Phase::AwaitingPayment { .. } => GameCommand::PayDebt,
                _ => GameCommand::EndTurn,
            };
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
                ServerMessage::MatchUpdated { view, .. } => Some(view),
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

/// Asks for a street and gives nothing. A legal proposal, if an ambitious one.
fn asking_for(street: PropertyId) -> Terms {
    Terms {
        gives: Bundle::default(),
        receives: Bundle {
            cash: Money::ZERO,
            properties: [street].into_iter().collect(),
        },
    }
}

fn poor_content() -> Content {
    let mut content = Content::embedded().unwrap();
    let mut rules = content.rules.as_ref().clone();
    rules.starting_cash = Money::from_cents(100).unwrap();
    rules.salary = Money::ZERO;
    content.rules = Arc::new(rules);
    content
}

#[test]
fn t01_two_to_six_players() {
    let mut table = Table::open();
    table.join(HOST, "Ana").unwrap();
    assert_eq!(
        table.send(HOST, RoomCommand::StartMatch, 0),
        Err("not_enough_players".to_string())
    );
    for (index, name) in ["Bia", "Caio", "Davi", "Eva", "Fábio"].iter().enumerate() {
        table.join(LinkId(10 + index as u64), name).unwrap();
    }
    assert_eq!(table.join(LinkId(99), "Gil"), Err(RoomError::RoomFull));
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
        assert!(now < 3_600_000, "the match never ended");
        let view = table.view(GUEST).clone();
        if view.turn == PlayerId(1) && table.room_view(GUEST).pause.is_none() {
            let command = match view.phase {
                Phase::AwaitingRoll => GameCommand::RollDice,
                Phase::AwaitingPurchase { .. } => GameCommand::DeclinePurchase,
                Phase::AwaitingPayment { .. } => GameCommand::DeclareBankruptcy,
                Phase::AwaitingEndTurn => GameCommand::EndTurn,
                Phase::Finished { .. } => continue,
            };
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
    assert_eq!(
        table.join(LinkId(3), "Caio"),
        Err(RoomError::MatchInProgress)
    );
}

#[test]
fn avatars_are_unique() {
    let mut table = Table::open();
    table.join(HOST, "Ana").unwrap();
    table.join(GUEST, "Bia").unwrap();
    let avatar = |avatar| RoomCommand::SetAvatar { avatar };
    assert_eq!(
        table.send(GUEST, avatar(0), 0),
        Err("avatar_unavailable".to_string())
    );
    assert_eq!(
        table.send(GUEST, avatar(200), 0),
        Err("avatar_unavailable".to_string())
    );
    table.send(GUEST, avatar(5), 0).unwrap();
}

#[test]
fn t06_a_repeated_command_runs_once_and_gets_the_same_answer() {
    let mut table = Table::in_match(Content::embedded().unwrap());
    let roll = RoomCommand::Play {
        command: GameCommand::RollDice,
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
        table.play(GUEST, command, now).unwrap();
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
    // Four seconds pass, the guest is away for thirty, and six more seconds are needed.
    table.drop_link(GUEST, now + 4_000);
    table.run_until(now + 4_000, now + 34_000);
    assert!(!closed(&table));
    table.resume(LinkId(9), &token, now + 34_000).unwrap();
    table.run_until(now + 34_000, now + 39_999);
    assert!(!closed(&table));
    table.run_until(now + 39_999, now + 40_000);
    assert!(closed(&table));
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
            let command = match view.phase {
                Phase::AwaitingRoll => GameCommand::RollDice,
                Phase::AwaitingPurchase { .. } => GameCommand::DeclinePurchase,
                Phase::AwaitingPayment { .. } => GameCommand::DeclareBankruptcy,
                _ => GameCommand::EndTurn,
            };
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
        let command = match view.phase {
            Phase::AwaitingRoll => GameCommand::RollDice,
            Phase::AwaitingPurchase { .. } => GameCommand::BuyProperty,
            Phase::AwaitingPayment { .. } => GameCommand::PayDebt,
            _ => GameCommand::EndTurn,
        };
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
                assert_eq!(public, ["bankrupt", "id", "neighborhoods", "position"]);
            }
        }
    }
    let sizes = table.inbox[&HOST.0]
        .iter()
        .map(|it| serde_json::to_vec(it).unwrap().len());
    assert!(sizes.max().unwrap() < 4 * 1024, "views should stay small");
}
