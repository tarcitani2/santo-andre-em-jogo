class_name E2eDriver
extends Node
## Scripted player for scripts/e2e.ps1. It presses the same buttons a person would, so it
## covers interface, bridge, network and server together.
##
## Arguments after `--`: --e2e=host|buyer|rival --e2e-dir=<shared folder> [--e2e-clients=N]

const TIMEOUT_SECONDS := 25.0
const TURNS_AFTER_RETURN := 6
const MINUTES := 30

var _role: String = ""
var _folder: String = ""
var _clients: int = 3
## Turns started so far, counted from the events so that every client agrees.
var _turns: int = 0
var _frame_ms: PackedFloat32Array = []

@onready var main: Node = get_parent()
@onready var client: GameClient = main.get("client")


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var parts := argument.split("=", true, 1)
		match parts[0]:
			"--e2e":
				_role = parts[1]
			"--e2e-dir":
				_folder = parts[1]
			"--e2e-clients":
				_clients = parts[1].to_int()
	client.command_refused.connect(func(code: String) -> void: _say("REFUSED " + code))
	client.match_updated.connect(_count_turns)
	_play.call_deferred()


func _process(delta: float) -> void:
	if _match().visible:
		_frame_ms.append(delta * 1000.0)


func _play() -> void:
	await _enter_room()
	await _start_match()
	await _trade()
	await _drop_and_return()
	await _finish()


func _enter_room() -> void:
	var menu: MenuScreen = main.get("menu")
	menu.player_name.text = {"host": "Ana", "buyer": "Bia", "rival": "Caio"}[_role]
	await _shot("menu")
	if _role == "host":
		menu.network.select(menu.network.item_count - 1)
		menu.host_button.pressed.emit()
		var address: String = await client.hosting
		_write("address.tmp", address)
		DirAccess.rename_absolute(_folder.path_join("address.tmp"), _folder.path_join("address.txt"))
	else:
		await _until(func() -> bool: return FileAccess.file_exists(_folder.path_join("address.txt")), "address")
		menu.address.text = FileAccess.get_file_as_string(_folder.path_join("address.txt"))
		menu.join_button.pressed.emit()
	var lobby: LobbyScreen = main.get("lobby")
	await _until(func() -> bool: return lobby.visible, "lobby")
	_say("SEATED %d" % _data().me)


func _start_match() -> void:
	var lobby: LobbyScreen = main.get("lobby")
	if _role == "host":
		lobby.time_goal.select(lobby.time_goal.get_item_index(MINUTES))
		lobby.time_goal.item_selected.emit(lobby.time_goal.selected)
	# A new goal asks everyone to confirm again, so nobody confirms before it arrives.
	await _until(func() -> bool: return _data().room["goals"]["time_limit_ms"] == MINUTES * GoalsText.MINUTE_MS, "goals")
	if _role == "host":
		await _until(func() -> bool:
			return _data().members().size() == _clients and not lobby.start_button.disabled, "everyone ready")
		await _shot("lobby")
		lobby.start_button.pressed.emit()
	else:
		lobby.ready_button.pressed.emit()
	await _until(func() -> bool: return _match().visible, "match")
	_say("MATCH")


## Buys and passes until the host owns a street. Then the buyer makes an offer for it, the
## rival outbids inside the window and the host picks the rival.
func _trade() -> void:
	await _play_until(func() -> bool: return not _data().properties_of(_host_id()).is_empty(), "first street")
	await _shot("board")
	var street := _data().properties_of(_host_id())[0]
	var screen := _match()
	if _role == "buyer":
		screen.offer_button.pressed.emit()
		var dialog := screen.offer_dialog
		dialog.target.select(dialog.target.get_item_index(street))
		dialog.target.item_selected.emit(dialog.target.selected)
		dialog.cash_input.value = 300.0
		await _shot("offer")
		dialog.submit_button.pressed.emit()
	await _until(func() -> bool: return not _data().negotiations().is_empty(), "offer")
	if _role == "host":
		await _press_in_panel("Aceitar")
	await _until(func() -> bool: return _data().has_open_window(), "window")
	_say("WINDOW")
	# With two people the original buyer may still raise their own offer.
	if _role == ("rival" if _clients > 2 else "buyer"):
		await _press_in_panel("Espera, eu pago mais!")
		screen.offer_dialog.cash_input.value = 350.0
		screen.offer_dialog.submit_button.pressed.emit()
	await _until(func() -> bool:
		return _data().negotiations()[0]["offers"].size() == 2, "rival offer")
	await _shot("dispute")
	var before := _data().my_cash()
	# The host may decide before this client draws another frame, so "already over" also counts.
	await _until(func() -> bool:
		var open := _data().negotiations()
		return open.is_empty() or open[0]["stage"]["stage"] == "deciding", "deadline")
	if _role == "host":
		var rival: int = _data().negotiations()[0]["offers"][1]["buyer"]
		await _press_in_panel("Fechar com %s" % _data().player_name(rival))
	await _until(func() -> bool: return _data().negotiations().is_empty(), "deal")
	if _data().owner_of(street) == _host_id():
		_fail("the street did not change hands")
	_say("DEAL %d" % (_data().my_cash() - before))


## The buyer's connection fails on purpose. Everyone sees the pause and then the return.
func _drop_and_return() -> void:
	# Nobody plays until the return, so here every client still counts the same turns.
	var target := _turns + TURNS_AFTER_RETURN
	if _role == "buyer":
		await get_tree().create_timer(0.5).timeout
		client.simulate_drop()
	await _until(func() -> bool:
		return (main.get("overlay") as CanvasLayer).visible if _role == "buyer" else _data().room["pause"] != null, "pause")
	await _shot("pause")
	await _until(func() -> bool:
		return not (main.get("overlay") as CanvasLayer).visible and _data().room["pause"] == null, "return")
	_say("BACK")
	await _play_until(func() -> bool: return _turns >= target, "more turns")


## Nobody acts any more, so everyone reports the same state. Then the host closes the room.
func _finish() -> void:
	var view := _data().view
	_say("PUBLIC " + JSON.stringify([view["turn"], view["phase"], view["players"], view["properties"]]))
	_say("CASH %d" % _data().my_cash())
	_report_performance()
	_write("done-%s" % _role, "")
	if _role == "host":
		await _until(func() -> bool:
			return DirAccess.get_files_at(_folder).count("done-buyer") == 1 and (_clients < 3 or FileAccess.file_exists(_folder.path_join("done-rival"))), "others done")
		_match().leave_button.pressed.emit()
		(main.get("confirm_leave") as ConfirmationDialog).confirmed.emit()
		var clean: bool = await client.server_stopped
		_say("SERVER_STOPPED %s" % clean)
	else:
		await _until(func() -> bool: return (main.get("menu") as MenuScreen).visible, "room closed")
		_say("CLOSED " + (main.get("menu") as MenuScreen).status.text)
	_say("OK")
	main.call("quit_game")


func _report_performance() -> void:
	_frame_ms.sort()
	var at := func(share: float) -> float: return _frame_ms[int((_frame_ms.size() - 1) * share)]
	_say("FRAME_MS p50=%.2f p95=%.2f p99=%.2f max=%.2f | draws=%d | mem=%.0f MB" % [
		at.call(0.5), at.call(0.95), at.call(0.99), at.call(1.0),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
	])


func _count_turns(events: Array, _view: Dictionary) -> void:
	for event: Dictionary in events:
		if event["event"] == "turn_started":
			_turns += 1


## Acts once per state on one's own turn, until something that everybody can observe.
func _play_until(condition: Callable, what: String) -> void:
	var acted_on: Array[Dictionary] = [{}]
	await _until(func() -> bool:
		if condition.call():
			return true
		var view := _data().view
		if _data().is_my_turn() and not is_same(view, acted_on[0]):
			acted_on[0] = view
			var screen := _match()
			var blocked := screen.main_button.disabled
			(screen.second_button if blocked else screen.main_button).pressed.emit()
		return false, what)


func _press_in_panel(text: String) -> void:
	var find := func() -> Array[Node]:
		return _match().negotiations.find_children("*", "Button", true, false).filter(
			func(node: Node) -> bool: return (node as Button).text == text)
	await _until(func() -> bool: return not find.call().is_empty(), "button " + text)
	(find.call()[0] as Button).pressed.emit()


func _data() -> MatchData:
	return main.get("data")


func _match() -> MatchScreen:
	return main.get("match_screen")


func _host_id() -> int:
	return _data().room["host"]


func _until(condition: Callable, what: String) -> void:
	var deadline := Time.get_ticks_msec() + int(TIMEOUT_SECONDS * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			_fail("timed out waiting for " + what)
			return
		await get_tree().process_frame


func _shot(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_folder.path_join("%s-%s.png" % [_role, title]))


func _write(file: String, content: String) -> void:
	var output := FileAccess.open(_folder.path_join(file), FileAccess.WRITE)
	output.store_string(content)
	output.close()


func _say(text: String) -> void:
	print("E2E %s %s" % [_role, text])


func _fail(reason: String) -> void:
	_say("FAIL " + reason)
	get_tree().quit(1)
