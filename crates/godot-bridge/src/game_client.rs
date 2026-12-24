use std::path::PathBuf;

use godot::prelude::*;
use sa_net_client::{Connection, ConnectionEvent};
use sa_protocol::{
    Bundle, Entry, GameCommand, Goals, Money, NegotiationId, OfferId, PlayerId, PropertyId,
    RoomCommand, ServerMessage, Terms,
};

use crate::convert::{to_array, to_dictionary};
use crate::hosted_server::{HostedServer, Startup};

/// The game's only door to the server. Methods send intentions; answers arrive as signals.
#[derive(GodotClass)]
#[class(init, base = Node)]
pub struct GameClient {
    /// Absolute path of the server executable.
    #[var]
    server_path: GString,
    /// Absolute path of the hosted server's log file.
    #[var]
    server_log_path: GString,
    connection: Option<Connection>,
    session: Option<Session>,
    hosted: Option<HostedServer>,
    /// Entry of the host, kept until the server reports its address.
    host_entry: Option<Entry>,
    base: Base<Node>,
}

/// What is needed to take the same seat back.
struct Session {
    address: String,
    token: Option<String>,
}

#[godot_api]
impl INode for GameClient {
    fn process(&mut self, _delta: f64) {
        self.poll_server();
        // A handler may close or replace the connection, so it is looked up every time.
        while let Some(event) = self.connection.as_mut().and_then(Connection::poll) {
            self.report(event);
        }
    }

    fn exit_tree(&mut self) {
        self.connection = None;
        if let Some(server) = self.hosted.take()
            && !server.stop()
        {
            godot_warn!("the hosted server did not end cleanly");
        }
    }
}

#[godot_api]
impl GameClient {
    /// The hosted server is listening at `address`.
    #[signal]
    fn hosting(address: GString);
    #[signal]
    fn welcomed(me: i64, room: VarDictionary);
    #[signal]
    fn room_changed(room: VarDictionary);
    #[signal]
    fn match_started(start: VarDictionary);
    #[signal]
    fn match_updated(events: VarArray, view: VarDictionary);
    #[signal]
    fn command_refused(code: GString);
    /// The connection is over. `code` is a refusal, a farewell or a network failure.
    #[signal]
    fn connection_ended(code: GString);
    /// The hosted process is gone.
    #[signal]
    fn server_stopped(clean: bool);

    #[func]
    fn core_version() -> GString {
        env!("CARGO_PKG_VERSION").into()
    }

    /// Exact amount, such as `R$ 1.250.000,00`.
    #[func]
    fn format_money(cents: i64) -> GString {
        Money::from_cents(cents).map_or_else(|_| "?".into(), |it| (&it.to_string()).into())
    }

    /// Short amount, such as `R$ 1,25 mi`.
    #[func]
    fn short_money(cents: i64) -> GString {
        Money::from_cents(cents).map_or_else(|_| "?".into(), |it| (&it.short()).into())
    }

    /// Starts the server on this computer and joins it as the host.
    #[func]
    fn host_room(
        &mut self,
        player_name: GString,
        room_name: GString,
        bind_ip: GString,
        port: i64,
        max_players: i64,
        password: GString,
    ) {
        if self.hosted.is_some() {
            self.end_connection("server_already_running");
            return;
        }
        let Ok(token) = random_token() else {
            self.end_connection("server_failed");
            return;
        };
        let config = serde_json::json!({
            "bind": bind_ip.to_string(),
            "port": port,
            "room_name": room_name.to_string(),
            "max_players": max_players,
            "password": password.to_string(),
            "host_token": &token,
        });
        let executable = PathBuf::from(self.server_path.to_string());
        let log = PathBuf::from(self.server_log_path.to_string());
        match HostedServer::start(&executable, &log, &config) {
            Ok(server) => {
                self.hosted = Some(server);
                self.host_entry = Some(Entry::Join {
                    name: player_name.to_string(),
                    password: None,
                    host_token: Some(token),
                });
            }
            Err(error) => {
                godot_error!("could not start {}: {error}", executable.display());
                self.end_connection("server_failed");
            }
        }
    }

    /// Joins a room at `ip:port`.
    #[func]
    fn join_room(&mut self, address: GString, player_name: GString, password: GString) {
        let password = Some(password.to_string()).filter(|text| !text.is_empty());
        let entry = Entry::Join {
            name: player_name.to_string(),
            password,
            host_token: None,
        };
        self.connect_to(address.to_string(), entry);
    }

    #[func]
    fn can_reconnect(&self) -> bool {
        self.session
            .as_ref()
            .is_some_and(|session| session.token.is_some())
    }

    /// Tries to take the same seat back after a drop.
    #[func]
    fn reconnect(&mut self) {
        let Some(session) = self.session.as_ref() else {
            return;
        };
        let Some(session_token) = session.token.clone() else {
            return;
        };
        self.connection = Some(Connection::open(
            session.address.clone(),
            Entry::Resume { session_token },
        ));
    }

    /// Cuts the connection and reports it exactly like a network failure.
    /// Only the end-to-end check uses it.
    #[func]
    fn simulate_drop(&mut self) {
        self.end_connection("connection_lost");
    }

    /// Leaves the room. If this game hosts it, the room ends for everyone.
    #[func]
    fn leave_room(&mut self) {
        self.connection = None;
        self.session = None;
        self.host_entry = None;
        if let Some(server) = self.hosted.as_mut() {
            server.request_stop();
        }
    }

    #[func]
    fn is_hosting(&self) -> bool {
        self.hosted.is_some()
    }

    #[func]
    fn set_ready(&mut self, ready: bool) {
        self.send(RoomCommand::SetReady { ready });
    }

    #[func]
    fn set_avatar(&mut self, avatar: i64) {
        // Out of range becomes a value that the server refuses.
        self.send(RoomCommand::SetAvatar {
            avatar: u8::try_from(avatar).unwrap_or(u8::MAX),
        });
    }

    /// Zero turns a goal off.
    #[func]
    fn set_goals(&mut self, minutes: i64, net_worth_cents: i64, neighborhoods: i64) {
        let goals = Goals {
            time_limit_ms: u64::try_from(minutes)
                .ok()
                .filter(|&it| it > 0)
                .map(|it| it.saturating_mul(60_000)),
            net_worth: Money::from_cents(net_worth_cents)
                .ok()
                .filter(|it| !it.is_zero()),
            neighborhoods: u8::try_from(neighborhoods).ok().filter(|&it| it > 0),
        };
        self.send(RoomCommand::SetGoals { goals });
    }

    #[func]
    fn start_match(&mut self) {
        self.send(RoomCommand::StartMatch);
    }

    #[func]
    fn roll_dice(&mut self) {
        self.play(GameCommand::RollDice);
    }

    #[func]
    fn buy_property(&mut self) {
        self.play(GameCommand::BuyProperty);
    }

    #[func]
    fn decline_purchase(&mut self) {
        self.play(GameCommand::DeclinePurchase);
    }

    #[func]
    fn pay_debt(&mut self) {
        self.play(GameCommand::PayDebt);
    }

    #[func]
    fn declare_bankruptcy(&mut self) {
        self.play(GameCommand::DeclareBankruptcy);
    }

    #[func]
    fn end_turn(&mut self) {
        self.play(GameCommand::EndTurn);
    }

    /// Offers cash and properties to `owner` in exchange for `wanted`.
    #[func]
    fn publish_offer(
        &mut self,
        owner: i64,
        cash: i64,
        offered: PackedInt32Array,
        wanted: PackedInt32Array,
    ) {
        let Some(terms) = self.parse_terms(cash, &offered, &wanted) else {
            return;
        };
        self.play(GameCommand::PublishOffer {
            owner: PlayerId(u8::try_from(owner).unwrap_or(u8::MAX)),
            terms,
        });
    }

    #[func]
    fn counter_offer(
        &mut self,
        negotiation: i64,
        version: i64,
        cash: i64,
        offered: PackedInt32Array,
        wanted: PackedInt32Array,
    ) {
        let Some(terms) = self.parse_terms(cash, &offered, &wanted) else {
            return;
        };
        self.play(GameCommand::CounterOffer {
            negotiation: NegotiationId(number(negotiation)),
            version: number(version),
            terms,
        });
    }

    #[func]
    fn accept_offer(&mut self, negotiation: i64, version: i64) {
        self.play(GameCommand::AcceptOffer {
            negotiation: NegotiationId(number(negotiation)),
            version: number(version),
        });
    }

    /// Refuses an offer received or withdraws one's own.
    #[func]
    fn close_offer(&mut self, negotiation: i64) {
        self.play(GameCommand::CloseOffer {
            negotiation: NegotiationId(number(negotiation)),
        });
    }

    #[func]
    fn intervene(
        &mut self,
        negotiation: i64,
        cash: i64,
        offered: PackedInt32Array,
        wanted: PackedInt32Array,
    ) {
        let Some(terms) = self.parse_terms(cash, &offered, &wanted) else {
            return;
        };
        let negotiation = NegotiationId(number(negotiation));
        self.play(GameCommand::Intervene { negotiation, terms });
    }

    #[func]
    fn choose_offer(&mut self, negotiation: i64, offer: i64, version: i64) {
        self.play(GameCommand::ChooseOffer {
            negotiation: NegotiationId(number(negotiation)),
            offer: OfferId(number(offer)),
            version: number(version),
        });
    }

    #[func]
    fn keep_property(&mut self, negotiation: i64) {
        self.play(GameCommand::KeepProperty {
            negotiation: NegotiationId(number(negotiation)),
        });
    }

    fn poll_server(&mut self) {
        let Some(server) = self.hosted.as_mut() else {
            return;
        };
        if self.host_entry.is_some() {
            match server.startup() {
                Startup::Pending => return,
                Startup::Ready(address) => {
                    if let Some(entry) = self.host_entry.take() {
                        self.connect_to(address.clone(), entry);
                        self.signals().hosting().emit(&address);
                    }
                    return;
                }
                Startup::Failed => {
                    self.host_entry = None;
                    self.end_connection("server_failed");
                    return;
                }
            }
        }
        if let Some(clean) = server.exited() {
            self.hosted = None;
            self.signals().server_stopped().emit(clean);
        }
    }

    fn report(&mut self, event: ConnectionEvent) {
        let message = match event {
            ConnectionEvent::Message(message) => *message,
            ConnectionEvent::Closed(cause) => {
                self.end_connection(cause.code());
                return;
            }
        };
        match message {
            ServerMessage::Welcome {
                me,
                session_token,
                room,
                current_match,
                ..
            } => {
                if let Some(session) = self.session.as_mut() {
                    session.token = Some(session_token);
                }
                let room = to_dictionary(&room);
                self.signals().welcomed().emit(i64::from(me.0), &room);
                if let Some(start) = current_match {
                    self.signals().match_started().emit(&to_dictionary(&start));
                }
            }
            ServerMessage::Closing { code, .. } => {
                // The room is over or refused us: the old session is worthless.
                self.session = None;
                self.end_connection(&code);
            }
            ServerMessage::RoomChanged { room } => {
                self.signals().room_changed().emit(&to_dictionary(&room));
            }
            ServerMessage::MatchStarted { start } => {
                self.signals().match_started().emit(&to_dictionary(&start));
            }
            ServerMessage::MatchUpdated { events, view, .. } => {
                let (events, view) = (to_array(&events), to_dictionary(&view));
                self.signals().match_updated().emit(&events, &view);
            }
            ServerMessage::Reply {
                error: Some(code), ..
            } => {
                self.signals().command_refused().emit(&code);
            }
            ServerMessage::Reply { error: None, .. } | ServerMessage::Pong => {}
        }
    }

    fn connect_to(&mut self, address: String, entry: Entry) {
        self.session = Some(Session {
            address: address.clone(),
            token: None,
        });
        self.connection = Some(Connection::open(address, entry));
    }

    fn end_connection(&mut self, code: &str) {
        self.connection = None;
        self.signals().connection_ended().emit(code);
    }

    fn play(&mut self, command: GameCommand) {
        self.send(RoomCommand::Play {
            command: Box::new(command),
        });
    }

    fn send(&mut self, command: RoomCommand) {
        if let Some(connection) = self.connection.as_mut() {
            connection.send(command);
        }
    }

    /// Converts the screen's numbers. Anything unrepresentable is refused right here.
    fn parse_terms(
        &mut self,
        cash: i64,
        offered: &PackedInt32Array,
        wanted: &PackedInt32Array,
    ) -> Option<Terms> {
        let ids = |list: &PackedInt32Array| {
            list.as_slice()
                .iter()
                .map(|&id| u8::try_from(id).ok().map(PropertyId))
                .collect()
        };
        let terms = Money::from_cents(cash)
            .ok()
            .zip(ids(offered))
            .zip(ids(wanted))
            .map(|((cash, offered), wanted)| Terms {
                gives: Bundle {
                    cash,
                    properties: offered,
                    ..Bundle::default()
                },
                receives: Bundle {
                    properties: wanted,
                    ..Bundle::default()
                },
            });
        if terms.is_none() {
            self.signals().command_refused().emit("money_out_of_range");
        }
        terms
    }
}

/// Identifiers come from the server, so a bad one can only be refused there.
fn number(value: i64) -> u32 {
    u32::try_from(value).unwrap_or(u32::MAX)
}

fn random_token() -> Result<String, getrandom::Error> {
    Ok(format!(
        "{:016x}{:016x}",
        getrandom::u64()?,
        getrandom::u64()?
    ))
}
