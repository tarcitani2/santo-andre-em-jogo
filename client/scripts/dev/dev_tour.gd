class_name DevTour
extends Node
## Walks alone through everything the developer mode offers: every situation, reaction, card,
## dialog and screen. scripts/tour.ps1 runs it and looks for errors; with a real window it also
## leaves one picture of each stop.

const PART_FLAG := "--dev-tour-part="
const TIMEOUT_SECONDS := 20.0
## With this, only the situations and dialogs whose name has these letters.
const ONLY_FLAG := "--dev-tour-only="
const STUCK_SECONDS := 6.0
## Without a window nobody is looking, so the pictures only have to run.
const TABLE_TAB := 3
const BLIND_PACE := 6.0
const GLANCE := 0.12

var _refusals: Array[String] = []
var _count := 0
var _stuck := 0.0
## While every key of the panel is pressed, some refusals are the right answer.
var _may_refuse := false
var _sees := DisplayServer.get_name() != "headless"

@onready var _dev: DevMode = get_parent()


func _ready() -> void:
	AudioServer.set_bus_mute(0, true)
	if not _sees:
		_dev.pace = BLIND_PACE
		_dev.lead_seconds = GLANCE
	_dev.client.command_refused.connect(func(code: String) -> void: _refusals.append(code))
	_walk.call_deferred()


func _walk() -> void:
	# Without a real window there is nowhere to put the panel, but it is still built.
	_dev.show_panel(_sees)
	var parts: Dictionary[String, Callable] = {"situacoes": _visit_situations, "animacoes": _visit_pictures, "janelas": _visit_dialogs, "telas": _visit_screens, "elenco": _visit_cast, "segredo": _visit_secret, "epocas": _visit_seasons, "painel": _visit_panel}
	for part: String in parts:
		if DevMode.argument(PART_FLAG) in ["", part]:
			await parts[part].call()
	print("TOUR OK %d" % _count)
	_dev.main.call("quit_game")


func _is_wanted(title: String) -> bool:
	var only := DevMode.argument(ONLY_FLAG)
	return only.is_empty() or Array(only.split(",")).any(func(piece: String) -> bool: return title.containsn(piece))


func _visit_situations() -> void:
	var groups := DevSituations.all()
	for group: String in groups:
		for item: DevSituations.Situation in groups[group]:
			if not _is_wanted(item.title):
				continue
			var seen: Array[int] = [0]
			var count := func(_events: Array, _view: Dictionary) -> void: seen[0] += 1
			_dev.client.match_updated.connect(count)
			await _dev.play_situation(item)
			if not item.then.is_empty():
				await _until(func() -> bool: return seen[0] > 0 or not _refusals.is_empty(), item.title)
			_dev.client.match_updated.disconnect(count)
			# The paper only comes in when the walk is over.
			if _sees:
				await _dev.wait(_dev.table.table_view.table.seconds_until_arrival())
			await _stop(item.title, 1.0)
	await _use_drawer_and_wheel()
	# Every seat sees the same table without a mistake.
	await _dev.play_situation(DevSituations.find("Caixa de propostas cheia"))
	for player: int in range(5, -1, -1):
		_dev.become(player)
		await _until(func() -> bool: return _dev.data().me == player, "seat %d" % player)
		await _stop("Visto por %d" % player, 0.3)


## With the mouse, as a person does.
func _use_drawer_and_wheel() -> void:
	await _dev.play_situation(DevSituations.find(DevMode.HOME))
	await _dev.wait(Drawer.LINGER + Drawer.SECONDS + 0.3)
	var drawer := _dev.table.desk.drawer
	var table := _dev.table.table_view.table
	_expect(not drawer.is_open, "the drawer opened with nothing to read")
	await _click(drawer.get_global_rect().position + Vector2(Drawer.PEEK / 2.0, 60))
	_expect(drawer.is_open, "the edge of the paper did not open the drawer")
	await _stop("Ficha puxada", 0.8)
	await _click(drawer.get_global_rect().position + Vector2(0, drawer.size.y / 2.0))
	_expect(not drawer.is_open, "the drawer did not go back")
	var middle := _dev.table.dice.get_global_rect().get_center()
	await _click(middle, MOUSE_BUTTON_WHEEL_UP, 12)
	_expect(table.is_zoomed(), "the wheel did not bring the board closer")
	await _stop("Tabuleiro de perto", 0.8)
	await _click(middle, MOUSE_BUTTON_WHEEL_DOWN, 12)
	_expect(not table.is_zoomed(), "the wheel did not take the board back")
	_dev.table.desk.inspect(_dev.data().space_of(9))
	await _dev.wait(0.2)
	_expect(drawer.is_open, "reading a street did not open the drawer")
	await _stop("Ficha de uma rua", 0.8)


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT, times := 1) -> void:
	for time: int in times:
		for is_down: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = button
			event.pressed = is_down
			event.position = get_tree().root.get_final_transform() * at
			event.global_position = event.position
			get_tree().root.push_input(event)
	await _dev.wait(0.5)


func _expect(is_right: bool, otherwise: String) -> void:
	if not is_right:
		_fail(otherwise)


func _visit_pictures() -> void:
	await _dev.play_situation(DevSituations.find(DevMode.HOME))
	for occasion: StringName in DevMode.OCCASIONS:
		await _dev.show_occasion(occasion, _count % 6, _count % 3)
		await _stop("Reação %s" % occasion, 0.8)
	_dev.table.impact.clear()
	for stage: int in 6:
		_dev.table.banter.skip()
		await _stop("Tédio %d" % (stage + 1), 1.6)
	for code: String in Cards.codes():
		await _dev.show_card(code, _count % 6)
		await _stop("Carta %s" % code, 1.0)
	_dev.table.card_layer.clear()
	_dev.table.impact.clear()
	await _dev.show_dice(6, 6)
	await _stop("Dados", 1.2)
	await _dev.show_pause(DevSituations.BIA)
	await _stop("Pausa", 0.4)


func _visit_dialogs() -> void:
	for dialog: StringName in DevPanel.DIALOGS:
		if not _is_wanted(dialog):
			continue
		await _dev.show_dialog(dialog)
		await _stop("Janela %s" % dialog, 0.9)
		if _dev.table.dialogs.get_child_count() == 0:
			_fail("%s did not open" % dialog)


func _visit_screens() -> void:
	for which: StringName in DevPanel.SCREENS:
		if not _is_wanted(which):
			continue
		await _dev.show_screen(which)
		# The opening is still running over the menu.
		await _stop("Tela %s" % which, 5.0 if which == &"menu" else 1.2)


## Everybody on the stage of the choice, and the large face of each feeling.
func _visit_cast() -> void:
	await _dev.show_screen(&"cast")
	# The first time, the pictures are still coming.
	await _dev.wait(1.5 if _sees else GLANCE)
	for character: int in Cast.open_count():
		(_dev.main.get("character") as CharacterScreen).visit(character)
		await _stop("Elenco %s" % Cast.short_title(character), 1.4)


## The code of the menu, typed as somebody would, and some moments of what it opens.
func _visit_secret() -> void:
	for fault: String in Voices.faults():
		_fail(fault)
	Preferences.secret_cast = false
	await _dev.show_screen(&"menu")
	await _dev.wait(1.0 if _sees else GLANCE)
	var menu := _dev.main.get("menu") as MenuScreen
	menu.open_join_form()
	_type(SecretCode.KEYS)
	_expect(_dev.main.get("secret") == null, "the code worked over a form")
	menu.close_form()
	# Without the last two, which here would press the first line of the menu.
	_type([KEY_UP, KEY_DOWN] as Array[Key] + SecretCode.KEYS.slice(1, 6))
	_expect(_dev.main.get("secret") == null, "the wrong code worked")
	# A third "up" does not spoil it, because the last two still count.
	_type([KEY_UP] as Array[Key] + SecretCode.KEYS.slice(0, 7))
	await _stop("Segredo a uma tecla", 0.25)
	_type([SecretCode.KEYS[-1]])
	var show := _dev.main.get("secret") as SecretReveal
	_expect(show != null and Preferences.secret_cast, "the code did nothing")
	if show == null:
		return
	show.is_frozen = true
	for beat: float in [0.1, 0.5, 2.3, 3.4, 5.6, 6.9, 9.15, 9.8, 10.8, 11.35, 11.95, 12.3, 12.75, 13.6, 14.18, 15.6, 17.5, 19.5, 21.5, 23.5, 25.5, 27.5, 29.5, 31.1, 32.7, 33.3, 34.3, 34.9, 35.4, 37.0, 42.0, 45.0, 49.5, 58.0]:
		show.seek(beat)
		await _stop("Segredo batida %05.2f" % beat, 0.2)
	show.is_frozen = false
	show.done.emit(true)
	await _stop("Segredo no elenco", 2.2)
	for character: int in range(Cast.open_count(), Cast.count()):
		(_dev.main.get("character") as CharacterScreen).visit(character)
		await _stop("Elenco %s" % Cast.short_title(character), 1.4)
	await _dev.show_screen(&"menu")
	await _dev.wait(GLANCE)
	# Now by itself: too early to leave, then straight to the end, and out to the menu.
	_type(SecretCode.KEYS)
	show = _dev.main.get("secret") as SecretReveal
	_expect(show != null, "the code works only once")
	_type([KEY_ESCAPE] as Array[Key])
	_expect(show.beat < SecretParty.FROM, "it was skipped by accident")
	await _until(func() -> bool: return show.beat > SecretReveal.SKIP_FROM, "the glass to break")
	_type([KEY_ESCAPE] as Array[Key])
	_expect(show.beat >= SecretParty.FROM, "Esc did not go to the end")
	await _until(func() -> bool: return show.beat > SecretParty.KEYS_AT, "the keys of the end")
	await _stop("Segredo ao vivo", 0.4)
	_type([KEY_ESCAPE] as Array[Key])
	await _until(func() -> bool: return _dev.main.get("secret") == null, "the way out")
	_expect((_dev.main.get("menu") as MenuScreen).is_bare(), "it did not go back to the menu")
	# Who asked for less movement goes straight to the end.
	Preferences.calm = true
	_type(SecretCode.KEYS)
	show = _dev.main.get("secret") as SecretReveal
	_expect(show != null and show.beat >= SecretParty.KEYS_AT, "the calm one is not at the end")
	await _stop("Segredo sem movimento", 0.4)
	_type([KEY_ESCAPE] as Array[Key])
	await _until(func() -> bool: return _dev.main.get("secret") == null, "the calm way out")
	Preferences.calm = false
	Preferences.secret_cast = false


## What each party leaves on the table. The days of each one are tested with the rules.
func _visit_seasons() -> void:
	await _dev.play_situation(DevSituations.find("Meio de jogo, minha vez"))
	await _dev.wait(Drawer.LINGER + Drawer.SECONDS + 0.3)
	var middle := _dev.table.dice.get_global_rect().get_center()
	for party: String in DevPanel.PARTIES:
		await _dev.show_season(DevPanel.PARTIES[party])
		await _stop("Enfeites %s" % party, 0.3)
		await _click(middle - Vector2(0, 150), MOUSE_BUTTON_WHEEL_UP, 12)
		await _stop("Enfeites %s de perto" % party, 0.8)
		await _click(middle, MOUSE_BUTTON_WHEEL_DOWN, 12)


func _type(keys: Array[Key]) -> void:
	for key: Key in keys:
		for is_down: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = key
			event.pressed = is_down
			get_tree().root.push_input(event)


## The panel itself, one tab at a time.
func _visit_panel() -> void:
	await _dev.play_situation(DevSituations.find(DevMode.HOME))
	for index: int in _dev.panel.tabs.get_tab_count():
		_dev.panel.tabs.current_tab = index
		await _stop("Painel %d" % index, 0.3, _dev.panel)
	_may_refuse = true
	for key: Node in _dev.panel.tabs.get_child(TABLE_TAB).find_children("*", "Button", true, false):
		if not key is OptionButton:
			(key as Button).pressed.emit()
			await _dev.wait(GLANCE)
	await _dev.play_situation(DevSituations.find(DevMode.HOME))
	_dev.follows_turn = true
	_dev.run([DevSteps.turn(DevSituations.CAIO)])
	await _until(func() -> bool: return _dev.data().me == DevSituations.CAIO, "the turn of Caio")
	_dev.follows_turn = false
	_dev.let_bots_play(true)
	_dev.run([DevSteps.turn(DevSituations.MAX)])
	await _until(func() -> bool: return _dev.data().turn() != DevSituations.MAX, "a bot")
	_dev.let_bots_play(false)
	_refusals.clear()
	_may_refuse = false


## A refused step may leave a stop waiting for something that never comes.
func _process(delta: float) -> void:
	_stuck = _stuck + delta if not _refusals.is_empty() and not _may_refuse else 0.0
	if _stuck > STUCK_SECONDS:
		_stuck = -INF
		_fail("stop %d was refused: %s" % [_count + 1, ", ".join(_refusals)])


## One stop: time to look, a picture and nothing refused.
func _stop(title: String, seconds: float, place: Window = get_tree().root) -> void:
	_count += 1
	await _dev.wait(seconds if _sees else GLANCE)
	if not _refusals.is_empty():
		_fail("%s was refused: %s" % [title, ", ".join(_refusals)])
	if _sees:
		await RenderingServer.frame_post_draw
		place.get_texture().get_image().save_png(DevMode.tour_folder().path_join("%03d %s.png" % [_count, title]).replace("?", ""))


func _until(condition: Callable, what: String) -> void:
	var deadline := Time.get_ticks_msec() + int(TIMEOUT_SECONDS * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			_fail("timed out waiting for " + what)
			return
		await get_tree().process_frame


func _fail(reason: String) -> void:
	print("TOUR FAIL " + reason)
	get_tree().quit(1)
