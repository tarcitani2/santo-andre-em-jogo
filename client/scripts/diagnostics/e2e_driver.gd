class_name E2eDriver
extends Node
## Scripted player for scripts/e2e.ps1. It presses the same buttons a person would, so it
## covers interface, bridge, network and server together.
##
## Arguments after `--`: --e2e=host|buyer|rival|late --e2e-dir=<shared folder> [--e2e-clients=N]
## [--e2e-train]

## On the own turn, with nothing happening.
const STUCK_MS := 25_000
## Who arrives late waits for most of the match before doing anything.
const LATE_SECONDS := 80.0
const TIMEOUT_SECONDS := 30.0
const TURNS_AFTER_RETURN := 6
## It may come only in the eighth round.
const TRAIN_SECONDS := 170.0
const MINUTES := 30
const OFFER := 300 * MoneyField.THOUSAND
const HIGHER_OFFER := 350 * MoneyField.THOUSAND
## Rents and taxes until the host has a street.
const SPARE := 250 * MoneyField.THOUSAND

var _role := ""
var _folder := ""
var _clients := 3
## Goes on playing until the Christmas train comes. Only from December to Epiphany.
var _wants_train := false
var _patience := TIMEOUT_SECONDS
## Turns started so far, counted from the events so that every client agrees.
var _turns := 0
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
			"--e2e-train":
				_wants_train = true
	if _role == "late":
		_patience = LATE_SECONDS
	client.command_refused.connect(func(code: String) -> void:
		_say("REFUSED " + code)
		# The keys were alive while the server was not listening.
		if _wants_train and code == "match_paused":
			_fail("somebody could press a key during the show"))
	client.match_updated.connect(_count_turns)
	_play.call_deferred()


func _process(delta: float) -> void:
	if _match().visible:
		_frame_ms.append(delta * 1000.0)


func _play() -> void:
	if _role == "late":
		await _until(func() -> bool: return FileAccess.file_exists(_folder.path_join("late.txt")), "the match to be going on")
		await _enter_room()
	else:
		await _enter_room()
		await _start_match()
		await _trade()
		await _drop_and_return()
	await _receive_late()
	if _wants_train:
		await _watch_the_train()
	await _finish()


func _enter_room() -> void:
	var menu: MenuScreen = main.get("menu")
	await _shot("menu")
	if _role == "host":
		menu.open_host_form()
		menu.host.player_name.text = "Ana"
		menu.host.network.select(menu.host.network.item_count - 1)
		await _shot("form")
		menu.host.main_key.pressed.emit()
		var address: String = await client.hosting
		_write("address.tmp", address)
		DirAccess.rename_absolute(_folder.path_join("address.tmp"), _folder.path_join("address.txt"))
	else:
		menu.open_join_form()
		menu.join.player_name.text = {"buyer": "Bia", "rival": "Caio"}.get(_role, "Davi")
		await _until(func() -> bool: return FileAccess.file_exists(_folder.path_join("address.txt")), "address")
		menu.join.address.text = FileAccess.get_file_as_string(_folder.path_join("address.txt"))
		menu.join.main_key.pressed.emit()
	# In the middle of a match there is no waiting room.
	await _until(func() -> bool: return _match().visible if _role == "late" else _lobby().visible, "room")
	_say("SEATED %d" % _data().me)


## Everybody changes character, so the room has to agree on it too.
func _start_match() -> void:
	var lobby := _lobby()
	# Two free ones apart for each seat, so nobody asks for the one another is asking for.
	Preferences.character = 3 + _data().me
	lobby.send_character()
	await _until(func() -> bool: return _data().character(_data().me) == Preferences.character, "new character")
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
	await _until(func() -> bool: return _match().starter_draw() != null and _match().starter_draw().has_landed(), "the draw")
	await _shot("draw")
	_say("STARTS %d" % _data().turn())


## Buys and passes until the host owns a street. Then the buyer makes an offer for it, the
## rival outbids inside the window and the host picks the rival.
func _trade() -> void:
	await _play_until(func() -> bool: return not _data().properties_of(_host_id()).is_empty(), "first street")
	await _shot("board")
	var street := _data().properties_of(_host_id())[0]
	var screen := _match()
	if _role == "buyer":
		screen.open_dialog(&"trade", {"owner": _host_id(), "property": street})
		screen.trade_dialog().cash.cents = OFFER
		await _shot("offer")
		screen.trade_dialog().submit.pressed.emit()
	await _until(func() -> bool: return not _data().negotiations().is_empty(), "offer")
	if _role == "host":
		await _press_on_paper("Aceitar")
	await _until(func() -> bool: return _data().has_open_window(), "window")
	_say("WINDOW")
	# Nobody makes offers from the prison.
	if _data().is_jailed(_data().me):
		screen.orders.pay_bail(_data().me)
		await _until(func() -> bool: return not _data().is_jailed(_data().me), "the bail")
	# With two people the original buyer may still raise their own offer.
	if _role == ("rival" if _clients > 2 else "buyer"):
		await _until(func() -> bool: return not screen.desk.is_quiet(), "keys")
		screen.desk.main_button.pressed.emit()
		await _until(func() -> bool: return screen.trade_dialog() != null, "cover dialog")
		screen.trade_dialog().cash.cents = HIGHER_OFFER
		screen.trade_dialog().submit.pressed.emit()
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
		await _press_on_paper("Fechar com %s" % _data().player_name(rival))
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


## Somebody arrives in the middle of the match, everybody sees them and their turn comes.
func _receive_late() -> void:
	if _role == "host":
		_write("late.txt", "")
	await _until(func() -> bool: return _data().view["players"].size() == _clients + 1, "who arrived late")
	if _match().people.get_child_count() != _clients:
		_fail("somebody is missing on the strip")
	await _shot("late")
	var newest: int = _data().view["players"][-1]["id"]
	await _play_until(func() -> bool: return _data().turn() == newest, "the first turn of who arrived late")
	_say("LATE %d" % newest)


## Everybody watches the same show, and nobody plays before it is over.
func _watch_the_train() -> void:
	_patience = TRAIN_SECONDS
	await _play_until(func() -> bool: return _match().train_scene() != null, "the train")
	var round_ := int(_data().view["round"])
	_say("TRAIN round %d, turn %d, presents %s" % [round_, _data().turn(), _data().gifts()])
	await _until(func() -> bool: return _match().train_scene() == null, "the end of the show")
	_say("TRAIN OVER")
	if _match().table_view.table.gifts.spaces().size() != _data().gifts().size():
		_fail("the board does not show every present")
	# Everybody has the same turns ahead, because nobody could play meanwhile.
	var target := _turns + TURNS_AFTER_RETURN
	await _play_until(func() -> bool: return _turns >= target, "the turns after the train")


## Nobody acts any more, so everyone reports the same state. Then the host closes the room.
func _finish() -> void:
	var view := _data().view
	_say("PUBLIC " + JSON.stringify([view["turn"], view["phase"], view["players"], _public_properties(view)]))
	_say("CASH %d" % _data().my_cash())
	_report_performance()
	_write("done-%s" % _role, "")
	if _role == "host":
		await _until(func() -> bool:
			return FileAccess.file_exists(_folder.path_join("done-buyer")) and FileAccess.file_exists(_folder.path_join("done-late")) and (_clients < 3 or FileAccess.file_exists(_folder.path_join("done-rival"))), "others done")
		_match().open_dialog(&"leave", null)
		await _until(func() -> bool: return main.get("question") != null, "question")
		_find_solid(main.get("question") as Node, "Encerrar para todos").pressed.emit()
		var clean: bool = await client.server_stopped
		_say("SERVER_STOPPED %s" % clean)
	else:
		var menu: MenuScreen = main.get("menu")
		await _until(func() -> bool: return menu.visible, "room closed")
		_say("CLOSED " + menu.status.text)
	_say("OK")
	main.call("quit_game")


## Works that a person could build are only shown to that person.
func _public_properties(view: Dictionary) -> Array:
	return (view["properties"] as Array).map(func(item: Dictionary) -> Array:
		return [item["owner"], item["quote"], item["rent"], item["building"]])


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
	var acted_at := [Time.get_ticks_msec()]
	await _until(func() -> bool:
		if condition.call():
			return true
		var view := _data().view
		var desk := _match().desk
		if _data().is_my_turn() and not is_same(view, acted_on[0]) and not desk.is_quiet() and _match().train_scene() == null:
			acted_on[0] = view
			acted_at[0] = Time.get_ticks_msec()
			if _data().phase_kind() == "awaiting_discard":
				_match().orders.discard(_data().my_cards()[0]["id"])
			elif _data().phase_kind() == "awaiting_payment" and int(_data().debt()["amount"]) > _data().my_cash():
				# The key would only open a question.
				_match().orders.go_bankrupt()
			elif _data().phase_kind() == "awaiting_purchase" and _data().me != _host_id() \
					and _data().my_cash() - _data().quote(_data().phase()["property"]) < HIGHER_OFFER + SPARE:
				# With bad luck they would have nothing left for the dispute.
				_match().orders.decline()
			else:
				(desk.second_button if desk.main_button.disabled else desk.main_button).pressed.emit()
		elif _data().is_my_turn() and Time.get_ticks_msec() - int(acted_at[0]) > STUCK_MS:
			acted_at[0] = Time.get_ticks_msec()
			_say("STUCK %s, quiet %s, key %s, acted %s, dialogs %d" % [view["phase"], desk.is_quiet(), desk.main_button.get("word"), is_same(view, acted_on[0]), _match().dialogs.get_child_count()])
		return false, what)


func _press_on_paper(text: String) -> void:
	var paper := _match().desk.paper
	await _until(func() -> bool: return _find_solid(paper, text) != null and not paper.is_quiet(), "button " + text)
	_find_solid(paper, text).pressed.emit()


func _find_solid(under: Node, word: String) -> SolidKey:
	for node: Node in under.find_children("*", "Button", true, false):
		if node is SolidKey and (node as SolidKey).word == word:
			return node
	return null


func _data() -> MatchData:
	return main.get("data")


func _match() -> MatchScreen:
	return main.get("match_screen")


func _lobby() -> LobbyScreen:
	return main.get("lobby")


func _host_id() -> int:
	return _data().room["host"]


func _until(condition: Callable, what: String) -> void:
	var deadline := Time.get_ticks_msec() + int(_patience * 1000.0)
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
