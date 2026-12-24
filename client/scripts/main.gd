extends Node
## Connects the network client to the screens and decides which one is visible.

const SERVER_FILE := "santo-andre-server.exe"
const RECONNECT_SECONDS := 2.0
const LAST_SOUND_SECONDS := 0.1
## Failures of the network, as opposed to refusals. Only these are worth retrying.
const RETRY_CODES: Array[String] = ["connection_lost", "unreachable"]

var data := MatchData.new()

var _reconnecting: bool = false

@onready var client: GameClient = $Client
@onready var stage: Stage = $Stage
@onready var menu: MenuScreen = $Menu
@onready var lobby: LobbyScreen = $Lobby
@onready var match_screen: MatchScreen = $Match
@onready var settings: SettingsPanel = $Settings
@onready var overlay: CanvasLayer = $Overlay
@onready var overlay_text: Label = %OverlayText
@onready var confirm_leave: ConfirmationDialog = $ConfirmLeave


## Runs before the screens are ready, because they read the preferences.
func _enter_tree() -> void:
	Preferences.frozen = _is_scripted()
	Preferences.restore()
	Preferences.apply(get_window())


func _ready() -> void:
	get_tree().auto_accept_quit = false
	client.server_path = _find_server()
	client.server_log_path = ProjectSettings.globalize_path("user://server.log")

	menu.host_requested.connect(client.host_room)
	menu.join_requested.connect(client.join_room)
	menu.settings_requested.connect(settings.open)
	menu.quit_requested.connect(quit_game)
	lobby.setup(client, stage)
	lobby.leave_requested.connect(_ask_to_leave)
	match_screen.setup(client, stage)
	match_screen.settings_requested.connect(settings.open)
	match_screen.leave_requested.connect(_ask_to_leave)
	%OverlayLeave.pressed.connect(_leave)

	client.hosting.connect(lobby.set_address)
	client.welcomed.connect(_on_welcomed)
	client.room_changed.connect(_on_room_changed)
	client.match_started.connect(_on_match_started)
	client.match_updated.connect(_on_match_updated)
	client.command_refused.connect(_on_command_refused)
	client.connection_ended.connect(_on_connection_ended)

	_show(menu)
	if _is_scripted():
		add_child(E2eDriver.new())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if client.is_hosting() and data.members().size() > 1:
			_confirm(quit_game)
		else:
			quit_game()


func quit_game(code := 0) -> void:
	Sounds.silence()
	await get_tree().create_timer(LAST_SOUND_SECONDS).timeout
	get_tree().quit(code)


func _find_server() -> String:
	var beside_game := OS.get_executable_path().get_base_dir().path_join(SERVER_FILE)
	if FileAccess.file_exists(beside_game):
		return beside_game
	return ProjectSettings.globalize_path("res://bin").path_join(SERVER_FILE)


func _show(screen: Control) -> void:
	for item: Control in [menu, lobby, match_screen]:
		item.visible = item == screen
	if screen == menu:
		stage.show_menu()


func _on_welcomed(me: int, room: Dictionary) -> void:
	_reconnecting = false
	overlay.hide()
	data.me = me
	_on_room_changed(room)


func _on_room_changed(room: Dictionary) -> void:
	data.room = room
	lobby.show_room(data)
	if room["stage"] == "lobby":
		# After a match the result stays on screen until the player leaves it.
		if not match_screen.is_showing_result():
			stage.show_lobby(data)
			_show(lobby)
	else:
		match_screen.show_room(data)


func _on_match_started(start: Dictionary) -> void:
	data.start(start)
	stage.show_match(data)
	match_screen.start(data)
	_show(match_screen)


func _on_match_updated(events: Array, view: Dictionary) -> void:
	data.view = view
	match_screen.update_match(events, data)


func _on_command_refused(code: String) -> void:
	var text := Messages.of(code)
	lobby.show_status(text)
	match_screen.show_refusal(text)


func _on_connection_ended(code: String) -> void:
	if code in RETRY_CODES and client.can_reconnect():
		_retry()
		return
	_reconnecting = false
	overlay.hide()
	client.leave_room()
	data = MatchData.new()
	match_screen.close_result()
	menu.show_status(Messages.of(code))
	_show(menu)


func _retry() -> void:
	overlay_text.text = "A conexão caiu. Tentando voltar para o seu lugar…"
	overlay.show()
	_reconnecting = true
	await get_tree().create_timer(RECONNECT_SECONDS).timeout
	if _reconnecting:
		client.reconnect()


func _ask_to_leave() -> void:
	if match_screen.is_showing_result() and data.room.get("stage") == "lobby":
		match_screen.close_result()
		stage.show_lobby(data)
		_show(lobby)
	elif client.is_hosting() and data.members().size() > 1:
		_confirm(_leave)
	else:
		_leave()


func _confirm(action: Callable) -> void:
	for connection: Dictionary in confirm_leave.confirmed.get_connections():
		confirm_leave.confirmed.disconnect(connection["callable"])
	confirm_leave.confirmed.connect(action, CONNECT_ONE_SHOT)
	confirm_leave.popup_centered()


func _leave() -> void:
	_reconnecting = false
	overlay.hide()
	client.leave_room()
	data = MatchData.new()
	match_screen.close_result()
	menu.show_status("")
	_show(menu)


## `-- --e2e=<role>` runs a scripted player. See scripts/diagnostics/e2e_driver.gd.
func _is_scripted() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--e2e="):
			return true
	return false
