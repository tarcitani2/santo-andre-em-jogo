use std::net::{IpAddr, Ipv4Addr, UdpSocket};
use std::path::{Path, PathBuf};
use std::time::Duration;

use godot::classes::Time;
use godot::prelude::*;
use sa_net_client::{Connection, ConnectionEvent, Search};
use sa_protocol::{Entry, Money, RoomCommand, ServerMessage};

use crate::convert::{from_dictionary, to_array, to_dictionary};
use crate::hosted_server::{HostedServer, Startup};
use crate::qr;
use crate::tunnel::{TunnelProcess, TunnelState};

const DEFAULT_WEB_PORT: u16 = 40_241;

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
    /// Absolute path of the static `web/` directory for mobile clients.
    #[var]
    web_dir_path: GString,
    connection: Option<Connection>,
    session: Option<Session>,
    hosted: Option<HostedServer>,
    hosted_is_dev: bool,
    web_address: Option<String>,
    tunnel: Option<TunnelProcess>,
    tunnel_url: Option<String>,
    search: Option<Search>,
    /// Entry of the host, kept until the server reports its address.
    host_entry: Option<Entry>,
    base: Base<Node>,
}

/// How long the goodbye may take. Closing the game waits for it.
const GOODBYE: Duration = Duration::from_millis(800);

/// What is needed to take the same seat back.
struct Session {
    address: String,
    token: Option<String>,
}

#[godot_api]
impl INode for GameClient {
    fn process(&mut self, _delta: f64) {
        self.poll_server();
        self.poll_tunnel();
        self.poll_search();
        // A handler may close or replace the connection, so it is looked up every time.
        while let Some(event) = self.connection.as_mut().and_then(Connection::poll) {
            self.report(event);
        }
    }

    fn exit_tree(&mut self) {
        self.stop_tunnel_internal();
        // The seat cannot be taken back after closing the game, so nobody should wait for it.
        if let Some(connection) = self.connection.take()
            && self.hosted.is_none()
        {
            let _ = connection.leave(GOODBYE).join();
        }
        self.search = None;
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
    /// The hosted server is serving the mobile PWA at `lan_url`.
    #[signal]
    fn hosting_web(lan_url: GString);
    #[signal]
    fn tunnel_ready(public_url: GString);
    #[signal]
    fn tunnel_failed(code: GString);
    #[signal]
    fn tunnel_stopped();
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
    /// Answer to `search_rooms`: a list of `FoundRoom`.
    #[signal]
    fn rooms_found(rooms: VarArray);
    /// The hosted process is gone.
    #[signal]
    fn server_stopped(clean: bool);

    #[func]
    fn core_version() -> GString {
        env!("CARGO_PKG_VERSION").into()
    }

    /// The holiday of this computer's date, by the same calendar of the rules, or nothing.
    #[func]
    fn season_today() -> GString {
        let day = serde_json::from_value(today()).ok();
        let code = day.and_then(sa_protocol::season_of).unwrap_or_default();
        GString::from(code.as_str())
    }

    /// Address of this computer in the network that reaches the internet, or nothing. Virtual
    /// networks, such as the ones of a virtual machine, never are that one.
    #[func]
    fn internet_ip() -> GString {
        GString::from(&internet_ip().map(|ip| ip.to_string()).unwrap_or_default())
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

    /// Starts the server on this computer and joins it as the host. A negative `character`
    /// leaves the choice to the server.
    #[func]
    #[allow(clippy::too_many_arguments, reason = "GDScript has no named arguments")]
    fn host_room(
        &mut self,
        player_name: GString,
        room_name: GString,
        bind_ip: GString,
        port: i64,
        max_players: i64,
        password: GString,
        character: i64,
    ) {
        let mut config = serde_json::json!({
            "bind": bind_ip.to_string(),
            "port": port,
            "room_name": room_name.to_string(),
            "max_players": max_players,
            "password": password.to_string(),
            "today": today(),
        });
        let web_dir = self.web_dir_path.to_string();
        if !web_dir.is_empty() && Path::new(&web_dir).exists() {
            config["web_port"] = DEFAULT_WEB_PORT.into();
            config["web_dir"] = web_dir.into();
        }
        self.hosted_is_dev = false;
        self.start_server(config, &player_name, character);
    }

    /// Opens a room of the developer mode, which only this computer can reach.
    #[func]
    fn host_dev_room(&mut self, player_name: GString, character: i64) {
        let config = serde_json::json!({
            "bind": "127.0.0.1",
            "port": 0,
            "room_name": "Modo dev",
            "dev": true,
        });
        self.hosted_is_dev = true;
        self.start_server(config, &player_name, character);
    }

    fn start_server(
        &mut self,
        mut config: serde_json::Value,
        player_name: &GString,
        character: i64,
    ) {
        if self.hosted.is_some() {
            self.end_connection("server_already_running");
            return;
        }
        let Ok(token) = random_token() else {
            self.end_connection("server_failed");
            return;
        };
        config["host_token"] = token.as_str().into();
        let executable = PathBuf::from(self.server_path.to_string());
        let log = PathBuf::from(self.server_log_path.to_string());
        match HostedServer::start(&executable, &log, &config) {
            Ok(server) => {
                self.hosted = Some(server);
                self.host_entry = Some(Entry::Join {
                    name: player_name.to_string(),
                    password: None,
                    host_token: Some(token),
                    character: u8::try_from(character).ok(),
                });
            }
            Err(error) => {
                godot_error!("could not start {}: {error}", executable.display());
                self.end_connection("server_failed");
            }
        }
    }

    /// Joins a room at `ip:port`. A negative `character` leaves the choice to the server.
    #[func]
    fn join_room(
        &mut self,
        address: GString,
        player_name: GString,
        password: GString,
        character: i64,
    ) {
        let password = Some(password.to_string()).filter(|text| !text.is_empty());
        let entry = Entry::Join {
            name: player_name.to_string(),
            password,
            host_token: None,
            character: u8::try_from(character).ok(),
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
        self.stop_tunnel_internal();
        if let Some(connection) = self.connection.take()
            && self.hosted.is_none()
        {
            drop(connection.leave(GOODBYE));
        }
        self.session = None;
        self.host_entry = None;
        self.web_address = None;
        self.hosted_is_dev = false;
        if let Some(server) = self.hosted.as_mut() {
            server.request_stop();
        }
    }

    #[func]
    fn is_hosting(&self) -> bool {
        self.hosted.is_some()
    }

    /// Starts a Cloudflare quick tunnel exposing the local mobile HTTP/WS endpoint.
    #[func]
    fn start_mobile_tunnel(&mut self, cloudflared_path: GString) {
        if self.hosted.is_none() || self.web_address.is_none() {
            self.signals().tunnel_failed().emit("tunnel_failed");
            return;
        }
        if self.hosted_is_dev {
            self.signals().tunnel_failed().emit("tunnel_dev_disabled");
            return;
        }
        let exe = PathBuf::from(cloudflared_path.to_string());
        if !exe.is_file() {
            self.signals().tunnel_failed().emit("tunnel_missing");
            return;
        }
        let Some(web_addr) = self.web_address.clone() else {
            self.signals().tunnel_failed().emit("tunnel_failed");
            return;
        };
        self.stop_tunnel_internal();
        let target = format!("http://{web_addr}");
        match TunnelProcess::start(&exe, &target) {
            Ok(process) => self.tunnel = Some(process),
            Err(error) => {
                godot_error!("could not start {}: {error}", exe.display());
                self.signals().tunnel_failed().emit("tunnel_failed");
            }
        }
    }

    /// Stops the active mobile tunnel, if any.
    #[func]
    fn stop_mobile_tunnel(&mut self) {
        if self.tunnel.is_some() || self.tunnel_url.is_some() {
            self.stop_tunnel_internal();
            self.signals().tunnel_stopped().emit();
        }
    }

    #[func]
    fn is_tunnel_running(&self) -> bool {
        self.tunnel.is_some()
    }

    #[func]
    fn mobile_lan_url(&self) -> GString {
        match self.web_address.as_deref() {
            Some(addr) => GString::from(&format!("http://{addr}")),
            None => GString::new(),
        }
    }

    #[func]
    fn mobile_public_url(&self) -> GString {
        self.tunnel_url.as_deref().unwrap_or_default().into()
    }

    /// Encodes up to 106 UTF-8 bytes into an offline QR matrix (`size`, `modules`).
    #[func]
    fn qr_matrix(text: GString) -> VarDictionary {
        let mut dict = VarDictionary::new();
        let Some(matrix) = qr::encode(&text.to_string()) else {
            return dict;
        };
        let modules = PackedByteArray::from(matrix.modules);
        let _ = dict.insert("size", i64::try_from(matrix.size).unwrap_or(0));
        let _ = dict.insert("modules", &modules);
        dict
    }

    /// Sends a move, such as `{"action": "build", "property": 3, "kind": "commercial"}`.
    /// The fields are those of `GameCommand`. Optional ones may be left out.
    #[func]
    fn play(&mut self, command: AnyDictionary) {
        match from_dictionary(&command) {
            Some(command) => self.send(RoomCommand::Play { command }),
            None => self.refuse_malformed(&command),
        }
    }

    /// Sends a command to the room, such as `{"kind": "set_ready", "ready": true}`.
    /// The fields are those of `RoomCommand`.
    #[func]
    fn room(&mut self, command: AnyDictionary) {
        match from_dictionary(&command) {
            Some(command) => self.send(command),
            None => self.refuse_malformed(&command),
        }
    }

    /// Looks for rooms in the networks of this computer. `rooms_found` arrives in a moment,
    /// even if the list is empty.
    #[func]
    fn search_rooms(&mut self) {
        if self.search.is_none() {
            self.search = Some(Search::start());
        }
    }

    fn poll_search(&mut self) {
        let found = self.search.as_mut().and_then(Search::poll);
        if let Some(rooms) = found {
            self.search = None;
            self.signals().rooms_found().emit(&to_array(&rooms));
        }
    }

    fn poll_tunnel(&mut self) {
        let event = self.tunnel.as_mut().and_then(TunnelProcess::poll);
        match event {
            Some(TunnelState::Ready(url)) => {
                self.tunnel_url = Some(url.clone());
                self.signals().tunnel_ready().emit(&url);
            }
            Some(TunnelState::Failed(code)) => {
                self.stop_tunnel_internal();
                self.signals().tunnel_failed().emit(code);
            }
            None => {}
        }
    }

    fn stop_tunnel_internal(&mut self) {
        self.tunnel_url = None;
        if let Some(mut process) = self.tunnel.take() {
            process.stop();
        }
    }

    fn poll_server(&mut self) {
        let Some(server) = self.hosted.as_mut() else {
            return;
        };
        if self.host_entry.is_some() {
            match server.startup() {
                Startup::Pending => return,
                Startup::Ready {
                    address,
                    web_address,
                } => {
                    if let Some(entry) = self.host_entry.take() {
                        self.web_address = web_address.clone();
                        self.connect_to(address.clone(), entry);
                        self.signals().hosting().emit(&address);
                        if let Some(web) = web_address {
                            self.signals().hosting_web().emit(&format!("http://{web}"));
                        }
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
            self.stop_tunnel_internal();
            self.hosted = None;
            self.web_address = None;
            self.hosted_is_dev = false;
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

    fn send(&mut self, command: RoomCommand) {
        if let Some(connection) = self.connection.as_mut() {
            connection.send(command);
        }
    }

    /// A mistake of a screen, never of the player.
    fn refuse_malformed(&mut self, command: &AnyDictionary) {
        godot_error!("malformed command: {command}");
        self.signals().command_refused().emit("malformed_command");
    }
}

/// The date of this computer, for the holidays.
fn today() -> serde_json::Value {
    let date = Time::singleton().get_date_dict_from_system();
    let field = |name: &str| date.get(name).and_then(|it| it.try_to::<i64>().ok());
    serde_json::json!({ "year": field("year"), "month": field("month"), "day": field("day") })
}

/// Windows only chooses the way out here: connecting a UDP socket sends nothing to anybody.
fn internet_ip() -> std::io::Result<IpAddr> {
    let socket = UdpSocket::bind((Ipv4Addr::UNSPECIFIED, 0))?;
    socket.connect((Ipv4Addr::new(1, 1, 1, 1), 53))?;
    Ok(socket.local_addr()?.ip())
}

fn random_token() -> Result<String, getrandom::Error> {
    Ok(format!(
        "{:016x}{:016x}",
        getrandom::u64()?,
        getrandom::u64()?
    ))
}
