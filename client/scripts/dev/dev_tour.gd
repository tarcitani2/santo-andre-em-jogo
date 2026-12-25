class_name DevTour
extends Node
## Walks alone through everything the developer mode offers: every situation, reaction, card,
## dialog and screen. scripts/tour.ps1 runs it and looks for errors; with a real window it also
## leaves one picture of each stop.

const PART_FLAG := "--dev-tour-part="
const TIMEOUT_SECONDS := 20.0
## Without a window nobody is looking, so the pictures only have to run.
const TABLE_TAB := 3
const BLIND_PACE := 6.0
const GLANCE := 0.12

var _refusals: Array[String] = []
var _count := 0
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
	var parts: Dictionary[String, Callable] = {"situacoes": _visit_situations, "animacoes": _visit_pictures, "janelas": _visit_dialogs, "telas": _visit_screens, "painel": _visit_panel}
	for part: String in parts:
		if DevMode.argument(PART_FLAG) in ["", part]:
			await parts[part].call()
	print("TOUR OK %d" % _count)
	_dev.main.call("quit_game")


func _visit_situations() -> void:
	var groups := DevSituations.all()
	for group: String in groups:
		for item: DevSituations.Situation in groups[group]:
			var seen: Array[int] = [0]
			var count := func(_events: Array, _view: Dictionary) -> void: seen[0] += 1
			_dev.client.match_updated.connect(count)
			await _dev.play_situation(item)
			if not item.then.is_empty():
				await _until(func() -> bool: return seen[0] > 0 or not _refusals.is_empty(), item.title)
			_dev.client.match_updated.disconnect(count)
			await _stop(item.title, 1.0)
	# Every seat sees the same table without a mistake.
	await _dev.play_situation(DevSituations.find("Caixa de propostas cheia"))
	for player: int in range(5, -1, -1):
		_dev.become(player)
		await _until(func() -> bool: return _dev.data().me == player, "seat %d" % player)
		await _stop("Visto por %d" % player, 0.3)


func _visit_pictures() -> void:
	await _dev.play_situation(DevSituations.find(DevMode.HOME))
	for occasion: StringName in DevMode.OCCASIONS:
		await _dev.show_occasion(occasion, _count % 6, _count % 3)
		await _stop("Reação %s" % occasion, 0.8)
	_dev.table.impact.clear()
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
		await _dev.show_dialog(dialog)
		await _stop("Janela %s" % dialog, 0.9)
		if _dev.table.dialogs.get_child_count() == 0:
			_fail("%s did not open" % dialog)


func _visit_screens() -> void:
	for which: StringName in DevPanel.SCREENS:
		await _dev.show_screen(which)
		await _stop("Tela %s" % which, 1.2)


## The panel itself, one tab at a time.
func _visit_panel() -> void:
	await _dev.play_situation(DevSituations.find(DevMode.HOME))
	for index: int in _dev.panel.tabs.get_tab_count():
		_dev.panel.tabs.current_tab = index
		await _stop("Painel %d" % index, 0.3, _dev.panel)
	# Some of these make no sense on this table, and then the refusal is the right answer.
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
