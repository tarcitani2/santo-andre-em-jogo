class_name MatchScreen
extends Control
## The match: whose turn it is, the private balance, the public disputes and the reactions.
## The state on screen is always the last one received; sounds and gestures may lag behind it.

signal leave_requested
signal settings_requested

const LOG_LINES := 3
const CASH_CHANGE_SECONDS := 3.0
const LAST_MINUTE_MS := 60_000
## How close the camera gets to a walk and to a dispute.
const CLOSE_ON_TURN := 0.18
const CLOSE_ON_WALK := 0.3
const CLOSE_ON_DISPUTE := 0.2
const CLOSE_ON_WINNER := 0.75
const EVENT_SOUNDS: Dictionary[String, StringName] = {
	"property_bought": &"cash", "obligation_paid": &"cash", "refund_paid": &"cash", "offer_published": &"poster",
	"offer_countered": &"poster", "rival_offer": &"poster", "window_opened": &"whistle", "deal_closed": &"stamp",
	"negotiation_closed": &"refused", "player_bankrupt": &"bankrupt", "match_finished": &"victory",
}

var _client: GameClient
var _stage: Stage
var _board: BoardView
var _data: MatchData
var _log: Array[String] = []
var _main_action: Callable
var _second_action: Callable
var _winner: int = MatchData.NOBODY
var _last_cash: int = 0
var _was_my_turn := false
## Local reading of the time limit. The official one belongs to the server.
var _time_left_ms := -1.0
## Who received each offer seen so far. Closing events do not repeat it.
var _offer_owners: Dictionary[int, int] = {}

@onready var cash: Label = %Cash
@onready var cash_change: Label = %CashChange
@onready var worth: Label = %Worth
@onready var players: VBoxContainer = %Players
@onready var clock: Label = %Clock
@onready var goals_text: Label = %Goals
@onready var log_panel: PanelContainer = %LogPanel
@onready var log_lines: VBoxContainer = %Log
@onready var turn_panel: PanelContainer = %TurnPanel
@onready var turn_text: Label = %Turn
@onready var dice: DiceView = %Dice
@onready var notice: Label = %Notice
@onready var main_button: Button = %MainAction
@onready var second_button: Button = %SecondAction
@onready var offer_button: Button = %OfferButton
@onready var negotiations: NegotiationPanel = %Negotiations
@onready var offer_dialog: OfferDialog = %OfferDialog
@onready var leave_button: Button = %LeaveButton
@onready var result: CenterContainer = %Result
@onready var balloons: Control = %Balloons
@onready var middle: VBoxContainer = %Middle


func _ready() -> void:
	main_button.pressed.connect(func() -> void: _run(_main_action))
	second_button.pressed.connect(func() -> void: _run(_second_action))
	leave_button.pressed.connect(leave_requested.emit)
	%BackButton.pressed.connect(leave_requested.emit)
	%SettingsButton.pressed.connect(settings_requested.emit)
	offer_button.pressed.connect(func() -> void: offer_dialog.open_new(_data))
	offer_dialog.submitted.connect(_send_offer)
	negotiations.last_seconds.connect(func(second: int) -> void: Sounds.play(&"tick", 1.0 + (3 - second) * 0.12))


func _process(delta: float) -> void:
	if not visible or _data == null or _data.view.is_empty():
		return
	_aim_camera()
	_run_clock(delta)
	var area := middle.get_global_rect()
	for balloon: Balloon in balloons.get_children():
		balloon.follow(_stage.camera.unproject_position(_board.head_of(balloon.speaker)), area)


func setup(client: GameClient, stage: Stage) -> void:
	_client = client
	_stage = stage
	_board = stage.board
	_board.stepped.connect(func() -> void: Sounds.play(&"step", randf_range(0.9, 1.1), 0.6))
	negotiations.accept_pressed.connect(func(item: Dictionary) -> void:
		client.accept_offer(item["id"], item["offers"][0]["version"]))
	negotiations.close_pressed.connect(func(item: Dictionary) -> void:
		client.close_offer(item["id"]))
	negotiations.keep_pressed.connect(func(item: Dictionary) -> void:
		client.keep_property(item["id"]))
	negotiations.choose_pressed.connect(func(item: Dictionary, offer: Dictionary) -> void:
		client.choose_offer(item["id"], offer["id"], offer["version"]))
	negotiations.counter_pressed.connect(func(item: Dictionary) -> void:
		offer_dialog.open_answer(_data, item, true))
	negotiations.intervene_pressed.connect(func(item: Dictionary) -> void:
		offer_dialog.open_answer(_data, item, false))


func start(data: MatchData) -> void:
	_data = data
	_winner = MatchData.NOBODY
	_was_my_turn = false
	_last_cash = data.my_cash()
	_log.clear()
	_offer_owners.clear()
	cash_change.text = ""
	negotiations.clear()
	offer_dialog.hide()
	result.hide()
	for balloon: Node in balloons.get_children():
		balloon.queue_free()
	_refresh()


func show_room(data: MatchData) -> void:
	var pause: Variant = data.room["pause"]
	negotiations.set_paused(pause != null)
	if _data == null or _data.board.is_empty():
		return
	_refresh()


func update_match(events: Array, data: MatchData) -> void:
	_data = data
	notice.text = ""
	var delay := 0.0
	for event: Dictionary in events:
		var line := EventText.describe(event, data)
		if not line.is_empty():
			_log.append(line)
		if event["event"] == "dice_rolled":
			_hush(event["player"])
			var faces: Array = event["dice"]
			dice.roll(faces[0], faces[1])
			Sounds.play(&"dice")
			delay = _board.walk(event["player"], event["from"], event["to"])
		else:
			_perform(event, delay)
	while _log.size() > LOG_LINES:
		_log.pop_front()
	_refresh()


func show_refusal(text: String) -> void:
	notice.text = text
	main_button.disabled = false
	second_button.disabled = false


func is_showing_result() -> bool:
	return visible and _winner != MatchData.NOBODY


func close_result() -> void:
	_winner = MatchData.NOBODY
	result.hide()


## Sound, gesture and line of one event, after the walk that caused it.
func _perform(event: Dictionary, delay: float) -> void:
	if event["event"] == "match_finished":
		_winner = event["winner"]
		_fill_result(event)
	var closed: int = _offer_owners.get(event.get("negotiation", -1), MatchData.NOBODY)
	var lines := Banter.react(event, closed)
	delay = maxf(delay, _board.seconds_until_arrival())
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if not visible:
		return
	if _winner != MatchData.NOBODY and event["event"] != "match_finished":
		return
	if EVENT_SOUNDS.has(event["event"]):
		Sounds.play(EVENT_SOUNDS[event["event"]])
	for line: Banter.Line in lines:
		_board.react(line.player, line.pose)
		_say(line.player, line.text)


## One balloon per person. The newest line wins.
func _say(player: int, text: String) -> void:
	_hush(player)
	if not Preferences.calm:
		balloons.add_child(Balloon.create(player, text))


## A line about one place makes no sense at the next one.
func _hush(player: int) -> void:
	for balloon: Balloon in balloons.get_children():
		if balloon.speaker == player:
			balloon.free()


func _aim_camera() -> void:
	if _winner != MatchData.NOBODY:
		_board.mark(MatchData.NOBODY)
		_stage.look(_board.place_of_player(_winner), CLOSE_ON_WINNER)
		return
	var disputes := _data.negotiations().filter(func(item: Dictionary) -> bool: return item["stage"]["stage"] != "open")
	if not disputes.is_empty():
		var street: int = disputes[0]["subject"][0]
		_board.mark(street)
		_stage.look(_board.place_of_property(street), CLOSE_ON_DISPUTE)
		return
	_board.mark(MatchData.NOBODY)
	var player := _data.turn()
	_stage.look(_board.place_of_player(player), CLOSE_ON_WALK if _board.is_walking(player) else CLOSE_ON_TURN)


func _refresh() -> void:
	for item: Dictionary in _data.negotiations():
		_offer_owners[item["id"]] = item["owner"]
	_board.refresh(_data)
	negotiations.show_view(_data)
	offer_button.disabled = _winner != MatchData.NOBODY or not _can_make_offer()
	_refresh_goals()
	_refresh_cash()
	_refresh_log()
	_refresh_players()
	_refresh_turn()


func _refresh_goals() -> void:
	var left: Variant = _data.view["time_left_ms"]
	_time_left_ms = -1.0 if left == null else float(left)
	clock.visible = left != null
	goals_text.text = GoalsText.reminder(_data.room["goals"])
	goals_text.visible = not goals_text.text.is_empty()
	_run_clock(0.0)


## Runs between updates and stops with the table during a pause.
func _run_clock(delta: float) -> void:
	if _time_left_ms < 0.0:
		return
	if _data.room.get("pause") == null and _winner == MatchData.NOBODY:
		_time_left_ms = maxf(0.0, _time_left_ms - delta * 1000.0)
	clock.text = "Acaba em %s" % GoalsText.clock(int(_time_left_ms))
	clock.modulate = Palette.POSTER if _time_left_ms <= LAST_MINUTE_MS else Color.WHITE


func _refresh_cash() -> void:
	var now := _data.my_cash()
	cash.text = GameClient.format_money(now)
	worth.text = "Patrimônio %s" % GameClient.format_money(_data.view["my_net_worth"])
	if now == _last_cash:
		return
	var gained := now > _last_cash
	cash_change.text = ("+ " if gained else "− ") + GameClient.short_money(absi(now - _last_cash))
	cash_change.modulate = Palette.POSTER if gained else Color("ff9aa2")
	_last_cash = now
	var fade := create_tween()
	fade.tween_interval(CASH_CHANGE_SECONDS)
	fade.tween_property(cash_change, "modulate:a", 0.0, 0.5)


func _refresh_log() -> void:
	for child: Node in log_lines.get_children():
		log_lines.remove_child(child)
		child.queue_free()
	log_panel.visible = not _log.is_empty()
	for index: int in _log.size():
		var line := Label.new()
		line.theme_type_variation = &"Muted"
		line.text = _log[index]
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.modulate.a = lerpf(0.55, 1.0, (index + 1.0) / _log.size())
		log_lines.add_child(line)


func _can_make_offer() -> bool:
	if _data.is_bankrupt(_data.me):
		return false
	for property: int in _data.property_count():
		var holder := _data.owner_of(property)
		if holder != MatchData.NOBODY and holder != _data.me:
			return true
	return false


func _refresh_players() -> void:
	for child: Node in players.get_children():
		players.remove_child(child)
		child.queue_free()
	for player: Dictionary in _data.view["players"]:
		players.add_child(_draw_player(player))


## The white row is the person in turn.
func _draw_player(player: Dictionary) -> PanelContainer:
	var id: int = player["id"]
	var in_turn := id == _data.turn() and _winner == MatchData.NOBODY
	var is_connected: bool = _data.member(id).get("connected", false)
	var row := PanelContainer.new()
	row.theme_type_variation = &"RowNow" if in_turn else &"Row"
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	row.add_child(line)
	var portrait := Portrait.create(_data.member(id).get("avatar", MatchData.NOBODY), 38.0)
	portrait.faded = player["bankrupt"] or not is_connected
	line.add_child(portrait)
	var who := Label.new()
	who.theme_type_variation = &"StrongDark" if in_turn else &"Strong"
	who.text = _data.player_name(id)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(who)
	var state := Label.new()
	state.theme_type_variation = &"MutedDark" if in_turn else &"Muted"
	var whole: int = player["neighborhoods"]
	if player["bankrupt"]:
		state.text = "faliu"
	elif not is_connected:
		state.text = "sem conexão"
	else:
		var streets := GoalsText.streets(_data.properties_of(id).size())
		state.text = streets if whole == 0 else GoalsText.neighborhoods(whole)
		state.tooltip_text = streets
	line.add_child(state)
	return row


func _refresh_turn() -> void:
	turn_panel.visible = _winner == MatchData.NOBODY
	if _winner != MatchData.NOBODY:
		_show_result()
		_set_actions("", Callable(), "", Callable())
		return
	var pause: Variant = _data.room.get("pause")
	if pause != null:
		_announce("Pausa: esperando %s voltar" % _data.player_name(pause["waiting_for"]), false)
		_set_actions("", Callable(), "", Callable())
		return
	var mine := _data.is_my_turn()
	_announce("Sua vez" if mine else "Vez de %s" % _data.player_name(_data.turn()), mine)
	if mine and not _was_my_turn:
		Sounds.play(&"turn")
	_was_my_turn = mine
	if not mine:
		_set_actions("", Callable(), "", Callable())
		return

	var phase := _data.phase()
	match String(phase["kind"]):
		"awaiting_roll":
			_set_actions("Lançar dados", _client.roll_dice, "", Callable())
			main_button.disabled = _data.has_open_window()
		"awaiting_purchase":
			var property: int = phase["property"]
			var price := _data.quote(property)
			if notice.text.is_empty():
				notice.text = "%s está à venda." % _data.property_name(property)
			_set_actions("Comprar por %s" % GameClient.format_money(price), _client.buy_property, "Deixar no banco", _client.decline_purchase)
			main_button.disabled = _data.my_cash() < price
		"awaiting_payment":
			var debt: int = phase["debt"]["amount"]
			_set_actions("Pagar %s" % GameClient.format_money(debt), _client.pay_debt, "Declarar falência", _client.declare_bankruptcy)
			main_button.disabled = _data.my_cash() < debt
			second_button.disabled = not main_button.disabled
			if main_button.disabled:
				notice.text = "Seu saldo não cobre a dívida. Negocie uma rua ou declare falência."
		"awaiting_end_turn":
			_set_actions("Encerrar turno", _client.end_turn, "", Callable())


## One's own turn is a poster. Everything else is a street plate.
func _announce(text: String, is_poster: bool) -> void:
	turn_panel.theme_type_variation = &"PosterPanel" if is_poster else &"Plate"
	turn_text.theme_type_variation = &"Brush" if is_poster else &"Heading"
	turn_text.text = text


func _show_result() -> void:
	if result.visible:
		return
	var face: Node = %WinnerFace
	for child: Node in face.get_children():
		child.queue_free()
	face.add_child(Portrait.create(_data.member(_winner).get("avatar", MatchData.NOBODY), 120.0))
	%WinnerText.text = "%s venceu!" % _data.player_name(_winner)
	for balloon: Node in balloons.get_children():
		balloon.queue_free()
	result.show()


## Only now does everyone see how much the others were worth.
func _fill_result(event: Dictionary) -> void:
	%WinnerNote.text = GoalsText.REASONS.get(event["reason"], "")
	var rows: Node = %Standings
	for child: Node in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	for standing: Dictionary in event["standings"]:
		var id: int = standing["player"]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		line.add_child(Portrait.create(_data.member(id).get("avatar", MatchData.NOBODY), 30.0))
		_add_cell(line, _data.player_name(id), &"StrongDark").size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_add_cell(line, "faliu" if standing["bankrupt"] else GoalsText.streets(standing["streets"]), &"MutedDark")
		var total := _add_cell(line, GameClient.format_money(standing["net_worth"]), &"StrongDark")
		total.custom_minimum_size.x = 158.0
		total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rows.add_child(line)


func _add_cell(line: HBoxContainer, text: String, variation: StringName) -> Label:
	var cell := Label.new()
	cell.text = text
	cell.theme_type_variation = variation
	line.add_child(cell)
	return cell


func _set_actions(main_text: String, main: Callable, second_text: String, second: Callable) -> void:
	_main_action = main
	_second_action = second
	main_button.text = main_text
	second_button.text = second_text
	main_button.visible = main.is_valid()
	second_button.visible = second.is_valid()
	main_button.disabled = false
	second_button.disabled = false


## Blocks repeated clicks until the server answers.
func _run(action: Callable) -> void:
	if action.is_valid():
		main_button.disabled = true
		second_button.disabled = true
		action.call()


func _send_offer(context: Dictionary, wanted: Array[int], money: int, offered: Array[int]) -> void:
	var asked := PackedInt32Array(wanted)
	var given := PackedInt32Array(offered)
	if context.is_empty():
		_client.publish_offer(_data.owner_of(wanted[0]), money, given, asked)
	elif context["stage"]["stage"] == "open":
		_client.counter_offer(context["id"], context["offers"][0]["version"], money, given, asked)
	else:
		_client.intervene(context["id"], money, given, asked)
