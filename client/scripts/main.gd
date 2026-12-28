extends Node
## Connects the network client to the screens and decides which one is visible.

const SERVER_FILE := "santo-andre-server.exe"
const RECONNECT_SECONDS := 2.0
const LAST_SOUND_SECONDS := 0.1
## How often an open menu asks whether it is time to look for a new version.
const NEWS_SECONDS := 30.0
## The crest stays longer before a match than between menus.
const MATCH_HOLD_SECONDS := 0.9
## Over the grain and under the curtain.
const SECRET_LAYER := 90
## Failures of the network, as opposed to refusals. Only these are worth retrying.
const RETRY_CODES: Array[String] = ["connection_lost", "unreachable"]

var data := MatchData.new()

var _reconnecting: bool = false
## The room that is opening asks for its internet link by itself.
var _wants_link := false
## Confirmation on the screen, if any.
var question: Modal
## Only in debug builds, or after the clicks in the credits.
var dev: DevMode
## Only while the secret cast is being unlocked.
var secret: SecretReveal

## Only in the installed game.
var updater: Updater
var _is_offering := false

@onready var client: GameClient = $Client
@onready var backdrop: Backdrop = $Backdrop
@onready var grain: Grain = $Grain
@onready var curtain: Curtain = $Curtain
@onready var menu: MenuScreen = $Menu
@onready var lobby: LobbyScreen = $Lobby
@onready var match_screen: MatchScreen = $Match
@onready var character: CharacterScreen = $Character
@onready var overlay: CanvasLayer = $Overlay


## Runs before the screens are ready, because they read the preferences.
func _enter_tree() -> void:
	Preferences.frozen = _is_scripted() or not DevMode.tour_folder().is_empty()
	Preferences.restore()
	Preferences.apply(get_window())


func _ready() -> void:
	get_tree().auto_accept_quit = false
	client.server_path = _find_server()
	client.server_log_path = ProjectSettings.globalize_path("user://server.log")
	client.web_dir_path = _find_web_dir()

	menu.host_requested.connect(_host)
	menu.join_requested.connect(_join)
	menu.search_requested.connect(client.search_rooms)
	menu.character_requested.connect(character.open.bind([] as Array[int]))
	menu.settings_requested.connect(SettingsDialog.open.bind(menu))
	menu.news_requested.connect(func() -> void:
		ChangelogDialog.open(menu)
		menu.announce_news())
	menu.credits_requested.connect(CreditsDialog.open.bind(menu, open_dev))
	menu.update_requested.connect(func() -> void: UpdateDialog.ask(menu, updater))
	menu.quit_requested.connect(quit_game)
	menu.secret_typed.connect(reveal_secret)
	menu.code.may_listen = func() -> bool:
		return menu.is_bare() and secret == null and not character.visible and not curtain.visible and not overlay.visible
	character.done.connect(_on_character_done)
	lobby.setup(client)
	lobby.leave_requested.connect(_ask_to_leave)
	lobby.character_requested.connect(character.open.bind(true))
	match_screen.setup(client)
	match_screen.leave_requested.connect(_ask_to_leave)
	_build_overlay()

	client.hosting.connect(lobby.set_address)
	client.hosting_web.connect(_on_web_ready)
	client.rooms_found.connect(menu.show_rooms)
	client.welcomed.connect(_on_welcomed)
	client.room_changed.connect(_on_room_changed)
	client.match_started.connect(_on_match_started)
	client.match_updated.connect(_on_match_updated)
	client.command_refused.connect(_on_command_refused)
	client.connection_ended.connect(_on_connection_ended)

	_put_on_screen(menu)
	if _is_scripted():
		# Several of these play at once, and nobody is listening.
		AudioServer.set_bus_mute(0, true)
		add_child(E2eDriver.new())
		return
	if DevMode.is_available():
		dev = DevMode.new()
		add_child(dev)
	if not DevMode.is_wanted():
		_open_game()
	if Updater.is_available():
		updater = Updater.new()
		add_child(updater)
		updater.found.connect(_offer_update)
		updater.ready_to_restart.connect(quit_game)
		updater.check()
		var again := Timer.new()
		again.timeout.connect(_look_for_news)
		add_child(again)
		again.start(NEWS_SECONDS)


## Five clicks on who made the game.
func open_dev() -> void:
	if dev == null:
		dev = DevMode.new()
		add_child(dev)
	dev.show_panel()


## Whoever left the game open also hears of a new version, but never in a room or a match.
func _look_for_news() -> void:
	if _is_menu_free():
		updater.check_again()


func _is_menu_free() -> bool:
	return menu.is_bare() and not curtain.visible and not character.visible and secret == null


## Waits for the menu to be free: a window never falls over what somebody is doing.
func _offer_update(version: String, bytes: int) -> void:
	if _is_offering:
		return
	_is_offering = true
	while not _is_menu_free():
		await get_tree().create_timer(0.3).timeout
	_is_offering = false
	UpdateDialog.open(menu, updater, version, bytes)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _is_host_of_others():
			_confirm(quit_game)
		else:
			quit_game()


func quit_game(code := 0) -> void:
	Sounds.silence()
	# The phones of the room hear that it is over.
	TunnelWatch.of(client).stop()
	await get_tree().create_timer(LAST_SOUND_SECONDS).timeout
	get_tree().quit(code)


func _find_server() -> String:
	var beside_game := OS.get_executable_path().get_base_dir().path_join(SERVER_FILE)
	if FileAccess.file_exists(beside_game):
		return beside_game
	return ProjectSettings.globalize_path("res://bin").path_join(SERVER_FILE)


func _find_web_dir() -> String:
	var base := OS.get_executable_path().get_base_dir()
	var pack := base.path_join("santo-andre-web.pak")
	if FileAccess.file_exists(pack):
		return pack
	var beside_game := base.path_join("web")
	if FileAccess.file_exists(beside_game.path_join("index.html")):
		return beside_game
	var in_repo := ProjectSettings.globalize_path("res://..").path_join("web")
	if FileAccess.file_exists(in_repo.path_join("index.html")):
		return in_repo
	return ""


func _open_game() -> void:
	if DisplayServer.get_name() == "headless":
		return
	Music.stop()
	curtain.shut()
	var opening := Opening.new()
	curtain.add_child(opening)
	opening.start(curtain.crest)
	await opening.done
	opening.queue_free()
	curtain.crest.lift = 0.0
	curtain.open()
	MenuSounds.play(&"room")
	Music.play(Music.MENU)


## Goes to another screen through the circle. Staying on the same one is not a passage.
func _show(screen: Control, hold := Curtain.HOLD_SECONDS) -> void:
	if screen.visible:
		_put_on_screen(screen)
	else:
		curtain.change(_put_on_screen.bind(screen), hold)


func _put_on_screen(screen: Control) -> void:
	for item: Control in [menu, lobby, match_screen]:
		item.visible = item == screen
	# The menu has the city and the match its own table, both over the whole window.
	backdrop.visible = screen == lobby
	# The pictures of the city already have the tooth of paper.
	grain.visible = screen != menu
	Music.play({menu: Music.MENU, lobby: Music.LOBBY, match_screen: Music.MATCH}[screen])


func _host(player: String, room: String, ip: String, port: int, max_players: int, password: String, wants_link: bool) -> void:
	_wants_link = wants_link
	client.host_room(player, room, ip, port, max_players, password, Preferences.character)


## The link takes minutes to exist, so it is asked for while the others arrive.
func _on_web_ready(_url: String) -> void:
	if _wants_link:
		_wants_link = false
		TunnelWatch.of(client).begin()


func _join(address: String, player: String, password: String) -> void:
	client.join_room(address, player, password, Preferences.character)


func _on_character_done() -> void:
	if lobby.visible:
		lobby.send_character()


func _on_welcomed(me: int, room: Dictionary) -> void:
	_reconnecting = false
	overlay.hide()
	data.me = me
	_on_room_changed(room)
	# The favourite character may already belong to somebody here.
	if not _is_dev_room():
		Preferences.character = data.character(me)


func _on_room_changed(room: Dictionary) -> void:
	data.set_room(room)
	lobby.show_room(data)
	if room["stage"] == "lobby":
		# After a match the result stays on screen until the player leaves it.
		if not match_screen.is_showing_result():
			if not lobby.visible:
				_show(lobby)
				MenuSounds.play(&"room")
	else:
		match_screen.show_room(data)


func _on_match_started(start: Dictionary) -> void:
	data.start(start)
	character.hide()
	var is_new := not match_screen.visible
	_show(match_screen, MATCH_HOLD_SECONDS)
	match_screen.start(data)
	if is_new and not _is_dev_room():
		match_screen.draw_starter(func() -> bool: return curtain.visible)
	if is_new:
		MenuSounds.play(&"start")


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
	if code == "incompatible_protocol" and updater != null:
		menu.close_form()
		updater.check()


func _retry() -> void:
	overlay.show()
	_reconnecting = true
	await get_tree().create_timer(RECONNECT_SECONDS).timeout
	if _reconnecting:
		client.reconnect()


func _ask_to_leave() -> void:
	if match_screen.is_showing_result() and data.room.get("stage") == "lobby":
		match_screen.close_result()
		_show(lobby)
	elif _is_host_of_others():
		_confirm(_leave)
	elif _is_playing():
		_confirm_quit()
	else:
		_leave()


## Nobody is left behind when a table of the developer mode closes.
func _is_host_of_others() -> bool:
	return client.is_hosting() and data.members().size() > 1 and not _is_dev_room()


## Still in a match that goes on without me.
func _is_playing() -> bool:
	return data.room.get("stage") == "match" and not data.view.is_empty() and not data.is_bankrupt(data.me) and not client.is_hosting()


func _confirm_quit() -> void:
	if not is_instance_valid(question):
		question = Dialogs.confirm(match_screen.dialogs, "Sair da partida?", "Você sai de vez: seu dinheiro e suas ruas voltam para o banco, e a mesa segue sem esperar. Se a conexão só cair, aí sim dá para voltar.", "Sair de vez", _leave)


func _is_dev_room() -> bool:
	return dev != null and dev.is_open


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
	_wants_link = false
	TunnelWatch.of(client).stop()
	if dev != null:
		dev.forget_room()
	data = MatchData.new()
	character.hide()
	match_screen.close_result()
	menu.show_status(reason)
	_show(menu)


## The code of the menu opens the secret cast, for good, and this is how it is celebrated.
func reveal_secret() -> void:
	if secret != null:
		return
	Preferences.secret_cast = true
	Preferences.save()
	var layer := CanvasLayer.new()
	layer.layer = SECRET_LAYER
	secret = SecretReveal.new()
	if DisplayServer.get_name() != "headless":
		secret.picture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	menu.code.clear()
	Music.cut()
	add_child(layer)
	layer.add_child(secret)
	var wants_cast: bool = await secret.done
	curtain.change(func() -> void:
		layer.queue_free()
		secret = null
		if wants_cast:
			character.open([] as Array[int])
			character.visit(Cast.open_count())
		Music.play(Music.MENU))


## `-- --e2e=<role>` runs a scripted player. See scripts/diagnostics/e2e_driver.gd.
func _is_scripted() -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--e2e="):
			return true
	return false


## What covers the match while this computer tries to come back.
func _build_overlay() -> void:
	var card := CardBox.create(18.0)
	card.custom_minimum_size.x = 480.0
	card.body.add_theme_constant_override(&"separation", 16)
	card.head("A conexão caiu", Palette.STRIKE, "network")
	card.write("Tentando voltar para o seu lugar. A partida espera por você.", &"Strong")
	var give_up := SolidKey.create("Desistir e ir para o menu", "exit", _leave, SolidKey.Tone.PAPER)
	MenuSounds.mark(give_up, &"back")
	card.body.add_child(give_up)
	overlay.get_node(^"Center").add_child(card)
