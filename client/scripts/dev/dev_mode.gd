class_name DevMode
extends Node
## The developer mode: a room that only this computer reaches, where one person commands every
## seat and arranges any table. The screens, the server and the rules are the real ones. A debug
## build has it from the start; in the exported game, five clicks in the credits create it. It
## stays shut in a real room, whose server refuses its commands anyway.
##
## F1 shows the panel, F2 repeats the last thing and F3 stops the pictures.

signal told(text: String, is_grave: bool)
## The room, the seat or the state is another one.
signal changed

## Where everything starts when there is no table yet.
const HOME := "Meio de jogo, minha vez"
const FLAG := "--dev"
const TOUR_FLAG := "--dev-tour="
const FOLLOW_SECONDS := 0.35
const STEP_SECONDS := 0.034
## Occasion: name on the panel, caption of the scene and whether it takes the whole screen.
const OCCASIONS: Dictionary[StringName, Array] = {
	&"covers": ["Cobre a oferta", "cobriu a oferta", true], &"outbid": ["Perde a dianteira", "perdeu a dianteira", true],
	&"buys": ["Compra", "fechou negócio", true], &"sells": ["Vende", "vendeu", false],
	&"refuses": ["Não vende", "não vende", true], &"was_refused": ["Leva um não", "levou um não", false],
	&"pays_rent": ["Paga aluguel", "pagou aluguel", false], &"pays_tax": ["Cai no imposto", "caiu no imposto", true], &"gets_rent": ["Recebe aluguel", "recebeu aluguel", false],
	&"in_debt": ["Fica devendo", "não tem como pagar", true], &"rescued": ["É perdoado", "respirou", false],
	&"attacks": ["Sabota", "jogou sabotagem", true], &"attacked": ["É sabotado", "foi atingido em cheio", true],
	&"defends": ["Se defende", "anulou tudo", true], &"builds": ["Constrói", "ergueu uma obra", false],
	&"jailed": ["Vai preso", "vai para a prisão", true], &"freed": ["É solto", "está na rua", false],
	&"foreclosed": ["Perde a garantia", "perdeu a garantia", true], &"bankrupt": ["Vai à falência", "faliu", true],
	&"wins": ["Vence", "venceu", true],
}

## Whether the room of this mode is open.
var is_open := false
var panel: DevPanel
var follows_turn := false
var bots_play := false
## Pace of the pictures, from 0 to 1. The server does not know about it.
var pace := 1.0:
	set(value):
		pace = value
		_apply_pace()
var is_frozen := false:
	set(value):
		is_frozen = value
		_apply_pace()

## Time to see the table before something happens on it.
var lead_seconds := 0.7

var _opening := false
## What goes to the server as soon as the room answers.
var _pending: Array[Array] = []
var _last := Callable()
var _salt := 0
## Grows with every new situation, so that late steps of the previous one are forgotten.
var _round := 0

@onready var main: Node = get_parent()
@onready var client: GameClient = main.get("client")
@onready var table: MatchScreen = main.get("match_screen")


static func is_available() -> bool:
	return OS.is_debug_build() and argument("--e2e=").is_empty()


## Asked for in the command line, so there is no opening and no menu.
static func is_wanted() -> bool:
	return is_available() and (FLAG in OS.get_cmdline_user_args() or not tour_folder().is_empty())


## Where the automatic tour leaves its pictures. Empty when there is no tour.
static func tour_folder() -> String:
	return argument(TOUR_FLAG)


## What follows `flag` in the command line, or nothing.
static func argument(flag: String) -> String:
	for item: String in OS.get_cmdline_user_args():
		if item.begins_with(flag):
			return item.trim_prefix(flag)
	return ""


func _ready() -> void:
	client.welcomed.connect(_on_welcomed)
	client.match_started.connect(changed.emit.unbind(1))
	client.match_updated.connect(_on_updated)
	client.command_refused.connect(func(code: String) -> void: told.emit("Recusado: " + Messages.of(code), true))
	client.connection_ended.connect(forget_room.unbind(1))
	((main.get("menu") as MenuScreen).get_node("%Version") as Label).text += " · F1 ABRE O MODO DESENVOLVEDOR"
	if not tour_folder().is_empty():
		add_child(DevTour.new())
	elif is_wanted():
		show_panel()
		play_situation(DevSituations.find(HOME))


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _input(event: InputEvent) -> void:
	if take_key(event):
		get_viewport().set_input_as_handled()


## The panel is another window and sends its keys here too.
func take_key(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or is_barred():
		return false
	match key.keycode:
		KEY_F1:
			show_panel(panel == null or not panel.visible)
		KEY_F2:
			repeat()
		KEY_F3:
			is_frozen = not is_frozen
			changed.emit()
		_:
			return false
	return true


## In a room with other people, or on the way to one.
func is_barred() -> bool:
	return not is_open and not _opening and (client.is_hosting() or client.can_reconnect())


## Leaves nothing of this mode behind for a real room.
func _withdraw() -> void:
	if panel != null:
		panel.hide()
	is_frozen = false
	pace = 1.0
	Season.forced = null


func show_panel(is_shown := true) -> void:
	if is_shown and is_barred():
		return
	if panel == null:
		panel = DevPanel.create(self)
		add_child(panel)
	if is_shown:
		panel.appear()
	else:
		panel.hide()


# --- What everybody uses ---

func data() -> MatchData:
	return main.get("data")


func has_match() -> bool:
	return is_open and not data().view.is_empty() and data().room.get("stage") == "match"


## Runs something and remembers it for F2.
func act(action: Callable) -> void:
	_last = action
	action.call()


func repeat() -> void:
	if _last.is_valid():
		_last.call()


## Sends the steps, opening the room or starting a match first when there is none. A refusal
## changes nothing.
func run(steps: Array) -> void:
	if not is_open:
		if _opening:
			return
		if client.is_hosting() or client.can_reconnect():
			told.emit("Saia da sala atual para usar isto.", true)
			return
		_opening = true
		_pending = [steps]
		told.emit("Abrindo a mesa de teste…", false)
		client.host_dev_room("Ana", Preferences.character)
		return
	if data().room.get("stage") != "match" and steps[0]["step"] != "restart":
		steps = DevSituations.find(HOME).setup + steps
	client.room({"kind": "dev", "steps": steps})


func play_situation(situation: DevSituations.Situation) -> void:
	_round += 1
	var mine := _round
	run(situation.setup)
	# The state that follows from the setup has to be on the screen first.
	await client.match_started
	await wait(lead_seconds)
	if mine != _round:
		return
	if not situation.then.is_empty():
		run(situation.then)
	if situation.dialog != &"":
		if not situation.then.is_empty():
			await client.match_updated
		if situation.dialog == DevSituations.READ:
			table.desk.inspect(data().space_of(situation.about))
		else:
			table.open_dialog(situation.dialog, situation.about)


## Real seconds, whatever the pace of the pictures.
func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


## The clock stops, but the pictures walk a little.
func step_picture() -> void:
	is_frozen = false
	await get_tree().create_timer(STEP_SECONDS).timeout
	is_frozen = true
	changed.emit()


func become(player: int) -> void:
	run([DevSteps.become(player)])


func let_bots_play(enabled: bool) -> void:
	bots_play = enabled
	run([DevSteps.bots(enabled)])


# --- Pictures only: the server does not hear about these ---

## Waits for a table to draw on, opening one when there is none.
func _reach_table() -> void:
	if not has_match():
		play_situation(DevSituations.find(HOME))
		await client.match_started
		await wait(lead_seconds)
	elif not table.visible:
		show_screen(&"table")


## `strength` is one of Lines, or below zero for what this computer uses.
func show_occasion(occasion: StringName, player: int, strength := -1) -> void:
	await _reach_table()
	_salt += 1
	var about := OCCASIONS[occasion]
	var beat := Director.Beat.new(player, occasion, about[2], "%s %s" % [data().player_name(player), about[1]])
	table.impact.clear()
	table.card_layer.clear()
	table.director.play(beat, _salt, strength)


func show_card(code: String, player: int) -> void:
	await _reach_table()
	table.card_layer.clear()
	var family := Cards.face(code).family
	var is_city := family == Cards.Family.CITY
	var is_private := family not in [Cards.Family.CITY, Cards.Family.LUCK, Cards.Family.GIFT]
	var headline := "Evento da cidade!" if is_city else ("Você guardou uma carta. Só você vê!" if is_private else ("%s abriu um presente!" if family == Cards.Family.GIFT else "%s tirou Sorte ou Revés!") % data().player_name(player))
	table.director.show_card(CardReveal.Notice.new(code, headline, -1 if is_city else data().character(player), "", is_private))
	Sounds.play(&"siren" if is_city else &"card")


func show_dice(first: int, second: int) -> void:
	await _reach_table()
	table.dice.roll(first, second)
	Sounds.play(&"dice")


## Another time of the year on the first screen or, away from it, on the rim of the table. The real
## one with null.
func show_season(party: Variant) -> void:
	if not (main.get("menu") as MenuScreen).visible:
		await _reach_table()
	Season.forced = party
	get_tree().call_group(Season.GROUP, &"dress")
	if (main.get("menu") as MenuScreen).visible:
		Music.play(Music.MENU)


## Somebody away, as everybody else sees it.
func show_pause(player: int) -> void:
	await _reach_table()
	var room := data().room.duplicate()
	room["pause"] = {"waiting_for": player, "remaining_ms": 60_000} if room.get("pause") == null else null
	data().set_room(room)
	table.show_room(data())


func show_screen(which: StringName) -> void:
	var menu: MenuScreen = main.get("menu")
	var character: CharacterScreen = main.get("character")
	var secret := main.get("secret") as SecretReveal
	if secret != null:
		secret.done.emit(false)
	character.hide()
	(main.get("overlay") as CanvasLayer).hide()
	for place: Node in [menu, table.dialogs]:
		for child: Node in place.get_children():
			if child is Overlay:
				child.queue_free()
	match which:
		&"table":
			if has_match():
				main.call("_show", table)
			else:
				play_situation(DevSituations.find(HOME))
		&"lobby":
			if not is_open:
				play_situation(DevSituations.find(HOME))
				await client.match_started
			(main.get("lobby") as LobbyScreen).show_room(data())
			main.call("_show", main.get("lobby"))
		&"guest":
			await _reach_table()
			(main.get("lobby") as LobbyScreen).show_room(_half_empty_room())
			main.call("_show", main.get("lobby"))
		&"starter":
			await play_situation(DevSituations.find("Mesa com oito"))
			table.draw_starter(func() -> bool: return false)
		&"train":
			await _reach_table()
			run([DevSteps.train(true)])
		&"train_back":
			await _reach_table()
			run([DevSteps.train(false)] if data().has_train() else [DevSteps.train(true), DevSteps.train(false)])
		&"offline":
			await _reach_table()
			(main.get("overlay") as CanvasLayer).show()
		&"opening":
			main.call("_open_game")
		&"curtain":
			(main.get("curtain") as Curtain).change(func() -> void: pass, 0.9)
		_:
			menu.close_form()
			if not menu.visible:
				main.call("_show", menu)
			match which:
				&"host":
					menu.open_host_form()
				&"join":
					menu.open_join_form()
				&"secret":
					main.call("reveal_secret")
				&"cast":
					character.open([] as Array[int])
				&"settings":
					SettingsDialog.open(menu)
				&"news":
					ChangelogDialog.open(menu)
				&"credits":
					CreditsDialog.open(menu)
				&"ask_update":
					UpdateDialog.ask(menu, null)
				&"update":
					var updater := Updater.new()
					menu.add_child(updater)
					UpdateDialog.open(menu, updater, "9.9.9", 12_000_000)
					updater.advanced.emit(0.4)


## The waiting room as somebody who has just come in sees it: three people, one without a
## connection, and one place that this room does not offer.
func _half_empty_room() -> MatchData:
	var seen := MatchData.new()
	var room := data().room.duplicate(true)
	room["members"] = (room["members"] as Array).slice(0, 3)
	room["max_players"] = 7
	room["host"] = room["members"][1]["id"]
	room["has_password"] = true
	room["members"][0]["ready"] = false
	room["members"][2]["connected"] = false
	seen.set_room(room)
	seen.me = room["members"][0]["id"]
	return seen


## Opens a dialog of the match. Some need a table where they make sense.
func show_dialog(dialog: StringName) -> void:
	await _reach_table()
	var about: Variant = _subject_of(dialog)
	if about is bool:
		var stage := DevSituations.find({&"counter": "Proposta para mim", &"cover": "Alguém paga mais?", &"pay_ahead": "Empréstimos correndo"}.get(dialog, "Construir"))
		await play_situation(stage)
		if not stage.then.is_empty():
			await client.match_updated
		about = _subject_of(dialog)
	for child: Node in table.dialogs.get_children():
		child.queue_free()
	if dialog.begins_with("person"):
		PersonDialog.open(table.dialogs, data(), table.orders, about, table.open_dialog)
	elif not about is bool:
		table.open_dialog(dialog, about)


## What each dialog is about on this table, or false when it needs another one.
func _subject_of(dialog: StringName) -> Variant:
	var mine := data().properties_of(data().me)
	match dialog:
		&"trade":
			return {}
		&"sale", &"bank_sale":
			return mine[0] if not mine.is_empty() else false
		&"target":
			for card: Dictionary in data().my_cards():
				if Cards.needs_street(card["code"]):
					return card
			return false
		&"works":
			for property: int in mine:
				if not (data().title(property).get("build_options", []) as Array).is_empty():
					return property
			return false
		&"pay_ahead":
			for loan: Dictionary in data().my_loans():
				if int(loan["borrower"]) == data().me:
					return int(loan["id"])
			return false
		&"permit":
			return {"property": 15, "neighbor": 16} if data().owner_of(16) != MatchData.NOBODY else false
		&"counter", &"cover":
			for item: Dictionary in data().negotiations():
				if item["stage"]["stage"] == ("open" if dialog == &"counter" else "window"):
					return item
			return false
		&"person":
			return posmod(data().me + 1, data().members().size())
		&"person_me":
			return data().me
	return null


func _apply_pace() -> void:
	Engine.time_scale = 0.0 if is_frozen else pace


func _on_welcomed(_me: int, _room: Dictionary) -> void:
	if _opening:
		_opening = false
		is_open = true
		told.emit("Mesa de teste aberta.", false)
		for steps: Array in _pending:
			run(steps)
		_pending.clear()
	elif is_barred():
		_withdraw()
	changed.emit()


func _on_updated(_events: Array, view: Dictionary) -> void:
	changed.emit()
	if not is_open or not follows_turn or view["phase"]["kind"] == "finished":
		return
	await wait(FOLLOW_SECONDS)
	if follows_turn and has_match() and data().turn() != data().me:
		become(data().turn())


## The table is gone, because it ended or because somebody walked out of it.
func forget_room() -> void:
	is_open = false
	_opening = false
	bots_play = false
	_pending.clear()
	changed.emit()
