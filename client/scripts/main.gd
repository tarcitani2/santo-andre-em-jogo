extends Node
## Connects the network client to the screens and decides which one is visible.

const SERVER_FILE := "santo-andre-server.exe"
const RECONNECT_SECONDS := 2.0
const LAST_SOUND_SECONDS := 0.1
## Failures of the network, as opposed to refusals. Only these are worth retrying.
const RETRY_CODES: Array[String] = ["connection_lost", "unreachable"]

var data := MatchData.new()

var _reconnecting: bool = false
## Confirmation on the screen, if any.
var question: Modal

@onready var client: GameClient = $Client
@onready var window: CityWindow = $CityWindow
@onready var menu: MenuScreen = $Menu
@onready var lobby: LobbyScreen = $Lobby
@onready var match_screen: MatchScreen = $Match
@onready var character: CharacterScreen = $Character
@onready var overlay: CanvasLayer = $Overlay
@onready var overlay_text: Label = %OverlayText


## Runs before the screens are ready, because they read the preferences.
func _enter_tree() -> void:
	Preferences.frozen = _is_scripted()
	Preferences.restore()
	Preferences.apply(get_window())


func _ready() -> void:
	get_tree().auto_accept_quit = false
	client.server_path = _find_server()
	client.server_log_path = ProjectSettings.globalize_path("user://server.log")

	menu.stage = window.stage
	menu.host_requested.connect(_host)
	menu.join_requested.connect(_join)
	menu.search_requested.connect(client.search_rooms)
	menu.character_requested.connect(character.open.bind([] as Array[int]))
	menu.settings_requested.connect(Dialogs.settings.bind(menu))
	menu.quit_requested.connect(quit_game)
	character.done.connect(_on_character_done)
	lobby.setup(client)
	lobby.leave_requested.connect(_ask_to_leave)
	lobby.character_requested.connect(character.open)
	match_screen.setup(client, window.stage)
	match_screen.window_changed.connect(func(area: Rect2) -> void:
		if match_screen.visible:
			window.show_in(area))
	match_screen.leave_requested.connect(_ask_to_leave)
	%OverlayLeave.pressed.connect(_leave)

	client.hosting.connect(lobby.set_address)
	client.rooms_found.connect(menu.show_rooms)
	client.welcomed.connect(_on_welcomed)
	client.room_changed.connect(_on_room_changed)
	client.match_started.connect(_on_match_started)
	client.match_updated.connect(_on_match_updated)
	client.command_refused.connect(_on_command_refused)
	client.connection_ended.connect(_on_connection_ended)
	get_viewport().size_changed.connect(_fit_window)

	menu.show_me()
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
	if screen != match_screen:
		window.stage.tour()
	_fit_window()


## The menus see the whole city. The match, only what is inside the board.
func _fit_window() -> void:
	if not match_screen.visible:
		window.show_in(get_viewport().get_visible_rect())


func _host(player: String, room: String, ip: String, port: int, max_players: int, password: String) -> void:
	client.host_room(player, room, ip, port, max_players, password, Preferences.look.to_dictionary(), Preferences.color)


func _join(address: String, player: String, password: String) -> void:
	client.join_room(address, player, password, Preferences.look.to_dictionary(), Preferences.color)


func _on_character_done() -> void:
	menu.show_me()
	if lobby.visible:
		lobby.send_character()


func _on_welcomed(me: int, room: Dictionary) -> void:
	_reconnecting = false
	overlay.hide()
	data.me = me
	_on_room_changed(room)
	# The favourite colour may already belong to somebody here.
	Preferences.color = data.member(me)["color"]


func _on_room_changed(room: Dictionary) -> void:
	data.set_room(room)
	lobby.show_room(data)
	if room["stage"] == "lobby":
		# After a match the result stays on screen until the player leaves it.
		if not match_screen.is_showing_result():
			if not lobby.visible:
				_show(lobby)
	else:
		match_screen.show_room(data)


func _on_match_started(start: Dictionary) -> void:
	data.start(start)
	character.hide()
	window.stage.show_match(data)
	_show(match_screen)
	match_screen.start(data)


func _on_match_updated(events: Array, view: Dictionary) -> void:
	data.view = view
	match_screen.update_match(events, data)


func _on_command_refused(code: String) -> void:
	var text := Messages.of(code)
	if match_screen.visible:
		match_screen.show_refusal(text)
	else:
		lobby.show_status(text)


func _on_connection_ended(code: String) -> void:
	if code in RETRY_CODES and client.can_reconnect():
		_retry()
		return
	_reconnecting = false
	overlay.hide()
	client.leave_room()
	_go_to_menu(Messages.of(code))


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
		_show(lobby)
	elif client.is_hosting() and data.members().size() > 1:
		_confirm(_leave)
	else:
		_leave()


func _confirm(action: Callable) -> void:
	if is_instance_valid(question):
		return
	var screen: Control = match_screen.dialogs if match_screen.visible else lobby
	question = Dialogs.confirm(screen, "Encerrar a sala?", "Você é o anfitrião. Ao sair, a sala acaba para todos e a partida não fica salva.", "Encerrar para todos", action)


func _leave() -> void:
	_reconnecting = false
	overlay.hide()
	client.leave_room()
	_go_to_menu("")


func _go_to_menu(reason: String) -> void:
	data = MatchData.new()
	character.hide()
	match_screen.close_result()
	menu.show_status(reason)
	_show(menu)


## `-- --e2e=<role>` runs a scripted player. See scripts/diagnostics/e2e_driver.gd.
func _is_scripted() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--e2e="):
			return true
	return false
