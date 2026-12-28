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
## In beats.
const SWEEP := 0.02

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
	var parts: Dictionary[String, Callable] = {"situacoes": _visit_situations, "animacoes": _visit_pictures, "rixas": _visit_feuds, "janelas": _visit_dialogs, "telas": _visit_screens, "elenco": _visit_cast, "segredo": _visit_secret, "trem": _visit_train, "tarifa": _visit_fares, "epocas": _visit_seasons, "inicio": _visit_dressed_menu, "uso": _visit_use, "painel": _visit_panel}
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


## What the characters have against each other: complete, and only among people who are at the table.
func _visit_feuds() -> void:
	for fault: String in Feuds.faults():
		_fail(fault)
	for title: String in ["Mesa com oito", DevMode.HOME]:
		await _dev.play_situation(DevSituations.find(title))
		await _dev.wait(0.3)
		await _listen_to_feuds(title)
	# The secret ones by themselves, and both casts at the same table.
	var seats := _dev.data().room["members"] as Array
	var before := seats.map(func(member: Dictionary) -> int: return member["character"])
	for table: Array in [["SZ Boys", Cast.SECRET_FROM, 1], ["Misturada", 1, 3]]:
		for seat: int in seats.size():
			seats[seat]["character"] = int(table[1]) + seat * int(table[2])
		await _listen_to_feuds(table[0])
	for seat: int in seats.size():
		seats[seat]["character"] = before[seat]
	# Somebody goes bankrupt: from then on nobody has anything to say to them.
	var data := _dev.data()
	var gone: Dictionary = data.view["players"][1]
	gone["bankrupt"] = true
	await _listen_to_feuds("Falido", int(gone["id"]))
	gone["bankrupt"] = false


func _listen_to_feuds(title: String, gone := MatchData.NOBODY) -> void:
	var banter := _dev.table.banter
	var data := _dev.data()
	var here: Array[int] = []
	for player: Dictionary in data.view["players"]:
		if int(player["id"]) != gone:
			here.append(int(player["id"]))
	var heard: Array[int] = [0]
	var listen := func(from: int, _pose: StringName, line: String, _seconds: float, to: int) -> void:
		if to == MatchData.NOBODY:
			return
		heard[0] += 1
		_expect(from in here and to in here, "%s: somebody who is not here (%d to %d)" % [title, from, to])
		var level := (Feuds.SAID[Cast.slug(data.character(from))][Cast.slug(data.character(to))] as Array).find(line)
		_expect(level >= 0, "%s: %s is not of that pair" % [title, line])
		_expect(level <= Preferences.language or Preferences.language == Lines.RAW, "%s: %s is too strong" % [title, line])
	banter.felt.connect(listen)
	var chosen := Preferences.language
	for strength: int in [Lines.CLEAN, Lines.LIGHT, Lines.RAW]:
		Preferences.language = strength
		for salt: int in 200:
			banter.rehearse(salt * 37 + 5)
	banter.felt.disconnect(listen)
	_expect(heard[0] == 1200, "%s: %d lines instead of 1200" % [title, heard[0]])
	banter.wake()
	banter.quarrel_now()
	await _stop("Rixa %s" % title, 0.6)
	await _dev.wait(Banter.REPLY_AFTER if _sees else 0.0)
	await _stop("Rixa %s, resposta" % title, 0.1)
	Preferences.language = chosen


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
		await _stop("Tela %s" % which, {&"menu": 5.0, &"credits": 3.4}.get(which, 1.2))
		if which == &"credits":
			await _question_a_suspect()


## A photo of the credits under the mouse says its line.
func _question_a_suspect() -> void:
	var photo: Polaroid = _dev.main.find_children("*", "Polaroid", true, false)[8]
	photo.mouse_entered.emit()
	await _stop("Tela credits, suspeito", 0.4)
	photo.mouse_exited.emit()
	photo = _dev.main.find_children("*", "Polaroid", true, false)[11]
	photo.mouse_entered.emit()
	await _stop("Tela credits, outro suspeito", 0.4)
	photo.mouse_exited.emit()


## Everybody on the stage of the choice, and the large face of each feeling.
func _visit_cast() -> void:
	await _dev.show_screen(&"cast")
	# The first time, the pictures are still coming.
	await _dev.wait(1.5 if _sees else GLANCE)
	for character: int in Cast.open_count():
		(_dev.main.get("character") as CharacterScreen).visit(character)
		await _stop("Elenco %s" % Cast.short_title(character), 1.4)


## The code of the menu, typed as somebody would, and some moments of what it opens.
## The Christmas train, moment by moment, and then what it leaves on the board.
## Each company, from the cheapest dice to the most expensive ones, at every moment that matters.
func _visit_fares() -> void:
	await _dev.play_situation(DevSituations.find(DevMode.HOME))
	var scene := _dev.table.fare
	var index := 0
	for property: int in _dev.data().property_spaces.size():
		if not _dev.data().is_company(property):
			continue
		var dice: Array = [[1, 2], [4, 3], [5, 5], [6, 6]][index]
		index += 1
		scene.set_process(false)
		scene.play({"player": index, "owner": (index + 2) % 6, "property": property, "dice": dice, "per_pip": 2_000_000, "amount": 2_000_000 * (int(dice[0]) + int(dice[1]))}, _dev.data())
		scene.get_child(1).call("roll", dice[0], dice[1])
		for time: float in [0.7, 1.4, 1.9, 3.3]:
			scene.seek(time)
			await _stop("Tarifa %d, %.1f" % [index, time], 0.9 if time < 1.0 else 0.2)
		scene.set_process(true)
		scene.clear()


func _visit_train() -> void:
	await _dev.play_situation(DevSituations.find("Mesa com oito"))
	await _dev.wait(0.5 if _sees else GLANCE)
	var before: int = _dev.data().view["time_left_ms"] if _dev.data().view.get("time_left_ms") != null else 0
	_dev.run([DevSteps.train(true)])
	await _until(func() -> bool: return _dev.table.train_scene() != null, "the train")
	var show := _dev.table.train_scene()
	show.is_frozen = true
	for beat: float in [0.6, 2.2, 3.6, 4.6, 6.0, 7.3, 8.6, 10.5, 12.4, 13.6, 14.6, 16.6, 18.0, 19.5, 20.5, 22.0, 23.5, 24.6, 25.6, 26.3, 26.8, 27.2, 28.2, 28.9, 30.0, 31.7]:
		if _is_wanted("Trem %04.1f" % beat):
			show.seek(beat)
			await _stop("Trem %04.1f" % beat, 0.25)
	await _sweep(show)
	show.is_frozen = false
	show.seek(TrainShow.LENGTH - 0.5)
	await _until(func() -> bool: return _dev.table.train_scene() == null, "the end of the show")
	var gifts := _dev.data().gifts()
	_expect(gifts.size() == 16, "there are %d presents for eight people" % gifts.size())
	_expect(_dev.table.table_view.table.gifts.spaces().size() == gifts.size(), "the board does not show every present")
	await _stop("Trem, presentes na mesa", 0.8)
	# The clock of the server comes back when everybody has seen it.
	await _until(func() -> bool: return _dev.data().view.get("time_left_ms") == null or int(_dev.data().view["time_left_ms"]) <= before, "the clock")
	await _dev.wait(16.0)
	for type: String in ["cash", "works", "rents", "card", "coal", "golden"]:
		_dev.run([DevSteps.gift(type)])
		await _dev.wait(0.3)
		await _stop("Trem, presente %s" % type, 0.6)
		_dev.table.card_layer.clear()
		_dev.table.impact.clear()
	_dev.run([DevSteps.train(false)])
	await _until(func() -> bool: return _dev.table.train_scene() != null, "the train to come back")
	show = _dev.table.train_scene()
	show.is_frozen = true
	for beat: float in [0.7, 2.5, 5.0, 7.0, 8.4, 9.5]:
		show.seek(beat)
		await _stop("Trem de volta %04.1f" % beat, 0.25)
	await _sweep(show)
	show.is_frozen = false
	show.seek(TrainShow.BACK_LENGTH - 0.3)
	await _until(func() -> bool: return _dev.table.train_scene() == null, "the end of the goodbye")
	await _stop("Trem, mesa limpa", 0.5)
	_expect(_dev.table.table_view.table.gifts.spaces().is_empty(), "the train forgot a present")
	# Whoever asked for less movement sees it from above, without a shake or a flash.
	var was_calm := Preferences.calm
	Preferences.calm = true
	_dev.run([DevSteps.train(true)])
	await _until(func() -> bool: return _dev.table.train_scene() != null, "the calm train")
	show = _dev.table.train_scene()
	show.is_frozen = true
	for beat: float in [6.0, 14.0, 25.5, 29.5]:
		show.seek(beat)
		await _stop("Trem calmo %04.1f" % beat, 0.25)
	await _sweep(show)
	show.is_frozen = false
	show.seek(TrainShow.LENGTH - 0.3)
	await _until(func() -> bool: return _dev.table.train_scene() == null, "the end of the calm show")
	Preferences.calm = was_calm


## Moment by moment, as close as the frames of a real show: what is wrong for an instant does not
## appear in a picture.
func _sweep(show: TrainScene) -> void:
	for step: int in int(show.length() / SWEEP):
		show.seek(step * SWEEP)
		await get_tree().process_frame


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
	# The same code on a keyboard without good arrows.
	_type([KEY_W, KEY_W, KEY_S, KEY_S, KEY_D, KEY_A, KEY_SPACE, KEY_ENTER] as Array[Key])
	show = _dev.main.get("secret") as SecretReveal
	_expect(show != null and show.beat >= SecretParty.KEYS_AT, "the calm one is not at the end")
	await _stop("Segredo sem movimento", 0.4)
	_type([KEY_ESCAPE] as Array[Key])
	await _until(func() -> bool: return _dev.main.get("secret") == null, "the calm way out")
	Preferences.calm = false
	Preferences.secret_cast = false


## What people asked for after playing, done with the keyboard and the mouse as they do it.
func _visit_use() -> void:
	if DevMode.argument(ONLY_FLAG).is_empty():
		await _type_amounts()
		await _build_where_it_stopped()
		await _skip_who_is_slow()
		await _force_debt_on_skip()
		await _answer_a_cover()
		await _look_at_a_full_table()
		await _watch_the_draw()
		await _sell_to_the_bank()
		await _pay_before_the_time()
		await _end_the_wait()
		await _keep_the_foot_in_order()
	elif _is_wanted("divida"):
		await _force_debt_on_skip()


func _type_amounts() -> void:
	await _dev.play_situation(DevSituations.find(DevMode.HOME))
	_dev.table.open_dialog(&"trade", {"owner": DevSituations.BIA, "property": 17})
	await _dev.wait(0.3)
	var dialog := _dev.table.trade_dialog()
	var line := dialog.cash.get("_input") as LineEdit
	var shows := func(text: String, what: String) -> void:
		# The line tells what changed at the end of the frame.
		await get_tree().process_frame
		await get_tree().process_frame
		_expect(line.text == text and dialog.cash.cents == int(text.replace("R$ ", "").replace(".", "")) * MoneyField.CENTS, "%s left '%s'" % [what, line.text])
	line.grab_focus()
	line.select_all()
	_write_letters("123456")
	await shows.call("R$ 123.456", "typing")
	_type([KEY_BACKSPACE, KEY_BACKSPACE] as Array[Key])
	await shows.call("R$ 1.234", "erasing")
	# Right after the point: there is no digit there, so the one before it goes.
	line.caret_column = 5
	_type([KEY_BACKSPACE] as Array[Key])
	await shows.call("R$ 234", "erasing over the point")
	line.caret_column = line.text.length()
	_write_letters("567,89")
	await shows.call("R$ 234.567", "typing cents")
	line.select_all()
	_write_letters("abc")
	await shows.call("R$ 0", "typing letters")
	for key: SolidKey in dialog.cash.find_children("*", "SolidKey", true, false):
		key.pressed.emit()
	# Taking away stops at zero, so -100, -50, +50 and +100 leave 150.
	await shows.call("R$ 150.000", "the four keys")
	line.select_all()
	_write_letters(str(_dev.data().my_cash() / MoneyField.CENTS + 1))
	await _dev.wait(0.1)
	_expect(dialog.submit.disabled, "an offer above the balance could be sent")
	await _stop("Uso, sem saldo", 0.4)
	line.select_all()
	_write_letters(str(_dev.data().my_cash() / MoneyField.CENTS))
	await _dev.wait(0.1)
	_expect(not dialog.submit.disabled, "an offer of the whole balance was refused")
	dialog.submit.pressed.emit()
	await _until(func() -> bool: return not _dev.data().negotiations().is_empty(), "the offer")


func _build_where_it_stopped() -> void:
	var desk := _dev.table.desk
	await _dev.play_situation(DevSituations.find(DevMode.HOME))
	_expect(desk.second_button.word.is_empty(), "there was a key to build before stopping anywhere")
	await _dev.play_situation(DevSituations.find("Parei na minha rua"))
	await _until(func() -> bool: return desk.second_button.word == "CONSTRUIR" and not desk.is_quiet(), "the key to build")
	desk.second_button.pressed.emit()
	await _stop("Uso, construir", 0.5)
	_dev.table.orders.build(9, "commercial")
	await _until(func() -> bool: return _dev.data().level(9) == 1, "the works")
	await _dev.wait(0.2)
	_expect(desk.second_button.word.is_empty(), "there was a second work in the same turn")


func _skip_who_is_slow() -> void:
	var desk := _dev.table.desk
	await _dev.play_situation(DevSituations.find("Demorou demais"))
	await _until(func() -> bool: return desk.main_button.word == "PULAR A VEZ" and not desk.is_quiet(), "the key to skip")
	desk.main_button.pressed.emit()
	await _until(func() -> bool: return _dev.data().turn() == DevSituations.CAIO, "the next turn")


func _force_debt_on_skip() -> void:
	var desk := _dev.table.desk
	var dialogs := _dev.table.dialogs

	# Flow A: debtor has sellable properties -> forced modal, Esc blocked, sell & pay.
	await _dev.play_situation(DevSituations.find("Dívida cobrada (tem ruas)"))
	await _until(func() -> bool: return desk.main_button.word == "PULAR A VEZ" and not desk.is_quiet(), "the key to skip debtor")
	desk.main_button.pressed.emit()
	await _until(func() -> bool: return _dev.data().is_debt_forced(), "forced debt state")
	_expect(_dev.data().turn() == DevSituations.BIA, "turn left the debtor when debt was forced")
	_expect(_dev.data().debt_deadline_ms() > 0, "forced debt deadline missing")
	_expect(desk.clock.visible, "desk countdown hidden during forced debt")
	await _stop("Uso, divida cobrada mesa", 0.4)

	_dev.become(DevSituations.BIA)
	await _until(func() -> bool: return _dev.data().me == DevSituations.BIA and dialogs.get_child_count() > 0, "forced debt dialog")
	await _stop("Uso, janela divida cobrada", 0.5)

	_type([KEY_ESCAPE] as Array[Key])
	await _dev.wait(0.2)
	_expect(dialogs.get_child_count() > 0, "forced debt dialog was closed by Escape")

	var rows := dialogs.find_children("*", "TickRow", true, false)
	var keys := dialogs.find_children("*", "SolidKey", true, false)
	_expect(rows.size() >= 1, "no sellable properties listed in forced debt dialog")
	var pay_key := keys[-1] as SolidKey
	_expect(pay_key.disabled, "pay key enabled before selecting enough properties")
	(rows[0] as TickRow).button_pressed = true
	await _dev.wait(0.2)
	_expect(not pay_key.disabled, "pay key stayed disabled after selecting property")
	await _stop("Uso, janela divida selecionada", 0.4)

	pay_key.pressed.emit()
	await _until(func() -> bool: return _dev.data().phase_kind() != "awaiting_payment" and not _dev.data().is_debt_forced(), "forced debt paid")
	_expect(not _dev.data().is_bankrupt(DevSituations.BIA), "debtor went bankrupt after paying")
	_expect(dialogs.get_child_count() == 0, "forced debt dialog stayed open after paying")

	# Flow B: debtor has no properties -> immediate automatic bankruptcy on skip vote.
	await _dev.play_situation(DevSituations.find("Dívida cobrada (sem ruas)"))
	await _until(func() -> bool: return desk.main_button.word == "PULAR A VEZ" and not desk.is_quiet(), "the key to skip broke debtor")
	desk.main_button.pressed.emit()
	await _until(func() -> bool: return _dev.data().is_bankrupt(DevSituations.EDU) and _dev.data().turn() != DevSituations.EDU, "automatic bankruptcy")
	await _stop("Uso, divida falencia automatica", 0.5)

	# Flow C: direct bankruptcy button inside the forced debt modal.
	await _dev.play_situation(DevSituations.find("Dívida cobrada (tem ruas)"))
	await _until(func() -> bool: return desk.main_button.word == "PULAR A VEZ" and not desk.is_quiet(), "the key to skip debtor again")
	desk.main_button.pressed.emit()
	await _until(func() -> bool: return _dev.data().is_debt_forced(), "forced debt state again")
	_dev.become(DevSituations.BIA)
	await _until(func() -> bool: return _dev.data().me == DevSituations.BIA and dialogs.get_child_count() > 0, "forced debt dialog again")
	var quit_keys := dialogs.find_children("*", "SolidKey", true, false)
	var bankrupt_key := quit_keys[-2] as SolidKey
	bankrupt_key.pressed.emit()
	await _until(func() -> bool: return _dev.data().is_bankrupt(DevSituations.BIA) and dialogs.get_child_count() == 0, "direct bankruptcy from dialog")


## Whoever loses the lead can answer at once: nothing large over the keys.
func _answer_a_cover() -> void:
	var table := _dev.table
	await _dev.play_situation(DevSituations.find("Cobriram a minha oferta"))
	await _until(func() -> bool: return table.impact.is_busy(), "the scene of the cover")
	_expect(not table.impact.is_large(), "a large scene hid the key of who lost the lead")
	await _stop("Uso, responder", 0.4)
	await _until(func() -> bool: return not table.desk.is_quiet(), "the keys")
	table.desk.main_button.pressed.emit()
	await _until(func() -> bool: return table.trade_dialog() != null, "the window to answer")
	_expect(table.trade_dialog().cash.cents == 800 * MoneyField.THOUSAND, "it did not start from the highest offer")


## Every face inside its card, and nobody over the news at the foot.
func _look_at_a_full_table() -> void:
	await _dev.play_situation(DevSituations.find("Mesa com oito"))
	await _dev.wait(0.3)
	var people := _dev.table.people
	_expect(people.get_child_count() == 7, "somebody is missing on a full table")
	for card: SeatCard in people.get_children():
		var face := card.find_children("*", "Portrait", true, false)[0] as Control
		_expect(card.get_global_rect().encloses(face.get_global_rect()), "a face goes out of its card")
	_expect(not people.get_children()[-1].get_global_rect().intersects(_dev.table.news.get_global_rect()), "the people are over the news")


## The light runs, stops on whoever really has the turn and leaves the table free.
func _watch_the_draw() -> void:
	await _dev.show_screen(&"starter")
	var draw := _dev.table.starter_draw()
	if draw == null:
		_fail("there was no draw")
		return
	var turn := _dev.data().turn()
	_expect(draw.starter_name() == ("Você" if turn == _dev.data().me else _dev.data().player_name(turn)), "the light will stop on somebody else")
	var has_landed: Array[bool] = [false]
	draw.landed.connect(func() -> void: has_landed[0] = true)
	await _stop("Uso, sorteio correndo", 1.1)
	await _until(func() -> bool: return has_landed[0], "the light to stop")
	await _stop("Uso, sorteio", 0.7)
	await _until(func() -> bool: return _dev.table.starter_draw() == null, "the draw to leave")


func _sell_to_the_bank() -> void:
	await _dev.play_situation(DevSituations.find("Devo e não tenho"))
	await _until(func() -> bool: return _dev.data().phase_kind() == "awaiting_payment", "the debt")
	var before := _dev.data().my_cash()
	var price := _dev.data().bank_price(9)
	_dev.table.open_dialog(&"bank_sale", 9)
	await _stop("Uso, vender ao banco", 0.5)
	var keys := _dev.table.dialogs.find_children("*", "SolidKey", true, false)
	_expect(not (keys[-1] as SolidKey).disabled, "what was chosen could not be sold")
	(keys[-1] as SolidKey).pressed.emit()
	await _until(func() -> bool: return _dev.data().owner_of(9) == MatchData.NOBODY, "the sale")
	_expect(_dev.data().my_cash() == before + price, "the bank paid something else")


func _pay_before_the_time() -> void:
	await _dev.play_situation(DevSituations.find("Empréstimos correndo"))
	await _until(func() -> bool: return not _dev.data().my_loans().is_empty(), "the loans")
	var tab := _dev.table.mine.debt_tab
	_expect(tab.visible, "nothing on my card tells that I owe")
	_expect(not _dev.table.people.get_global_rect().intersects(tab.get_global_rect()), "the tab of the debts is over the others")
	await _stop("Uso, dívidas no banco", 0.5)
	for child: Node in _dev.table.dialogs.get_children():
		child.queue_free()
	await _stop("Uso, aba da dívida", 0.4)
	tab.pressed.emit()
	await _stop("Uso, suas dívidas", 0.5)
	var loan := PayAheadDialog._loan(_dev.data(), null)
	var before := _dev.data().my_cash()
	var owed := int(loan["balance"])
	_dev.table.open_dialog(&"pay_ahead", loan["id"])
	await _dev.wait(0.2)
	var dialog := _dev.table.dialogs.get_children()[-1]
	var count := dialog.find_children("*", "OptionButton", true, false)[0] as OptionButton
	count.select(count.item_count - 1)
	count.item_selected.emit(count.selected)
	await _stop("Uso, adiantar parcelas", 0.5)
	(dialog.find_children("*", "SolidKey", true, false)[-1] as SolidKey).pressed.emit()
	await _until(func() -> bool: return _dev.data().my_loans().all(func(item: Dictionary) -> bool: return item["id"] != loan["id"]), "the end of the loan")
	_expect(_dev.data().my_cash() == before - owed, "it cost something else")


## Whoever opened the room does not have to wait for whoever dropped.
func _end_the_wait() -> void:
	await _dev.play_situation(DevSituations.find("Alguém paga mais?"))
	await _dev.show_pause(DevSituations.BIA)
	var desk := _dev.table.desk
	_expect(desk.main_button.word == "SEGUIR SEM ESPERAR" and not desk.main_button.disabled, "the host has to wait")
	await _stop("Uso, seguir sem esperar", 0.5)
	# A key that has just become something else is deaf for a moment.
	await _until(func() -> bool: return not desk.is_quiet(), "the key to listen")
	desk.second_button.pressed.emit()
	await _stop("Uso, expulsar", 0.5)
	_dev.table.dialogs.get_children()[-1].queue_free()
	await _dev.show_pause(DevSituations.BIA)
	_dev.table.open_dialog(&"cover", _dev.data().hot_negotiation())
	await _dev.wait(0.2)
	var cover := _dev.table.trade_dialog()
	_expect(cover != null and cover.submit.disabled, "a cover that beats nothing may be sent")
	await _stop("Uso, cobrir", 0.5)


## Two tools at each side of what is being said, never over it, whatever it is.
func _keep_the_foot_in_order() -> void:
	var desk := _dev.table.desk
	for title: String in ["Meio de jogo, minha vez", "Demorou demais", "Estou preso", "Parei na minha rua", "Alguém paga mais?"]:
		await _dev.play_situation(DevSituations.find(title))
		await _dev.wait(Drawer.LINGER + Drawer.SECONDS + 0.4)
		var said := Rect2()
		for part: Control in desk.moment.get_children():
			if part.visible:
				said = part.get_global_rect() if said.size == Vector2.ZERO else said.merge(part.get_global_rect())
		var left := 0
		for key: ToolKey in desk.tools.find_children("*", "ToolKey", true, false):
			var place := key.get_global_rect()
			_expect(not place.intersects(said), "%s: %s is over the row of the moment" % [title, key.word])
			_expect(Rect2(Vector2.ZERO, _dev.table.size).encloses(place), "%s: %s goes out of the screen" % [title, key.word])
			left += int(place.get_center().x < said.get_center().x)
		_expect(left == 2, "%s: %d tools at the left" % [title, left])
		await _stop("Uso, rodapé %d" % (_count + 1), 0.1)


func _write_letters(text: String) -> void:
	for letter: String in text:
		var event := InputEventKey.new()
		event.unicode = letter.unicode_at(0)
		event.pressed = true
		get_tree().root.push_input(event)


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
	await _dev.play_situation(DevSituations.find("Mesa com oito"))
	await _dev.show_season(Season.NEW_YEAR)
	await _stop("Enfeites com oito pessoas", 0.3)
	await _dev.show_season(null)


## The first screen of each holiday.
func _visit_dressed_menu() -> void:
	await _dev.show_screen(&"menu")
	await _until(func() -> bool: return _dev.main.get("menu").visible, "the first screen")
	await _dev.wait(1.5 if _sees else GLANCE)
	for party: String in DevPanel.PARTIES:
		await _dev.show_season(DevPanel.PARTIES[party])
		await _stop("Início %s" % party, 0.25)
	await _dev.show_season(null)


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
