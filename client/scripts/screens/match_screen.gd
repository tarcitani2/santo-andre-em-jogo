class_name MatchScreen
extends Control
## The match: the board on the table in 3D, everything else flat around it. Each piece has a
## place of its own and nothing else may enter it: my card and everybody else's on the left, round
## and city at the top, the paper on the right, the row of the moment and the tools at the foot. Only
## a face or a card may cover the board, one at a time, and the news leave while they do. What is written is always the last state received; the camera and the faces may
## lag behind it.

signal leave_requested

const LOG_LINES := 60
## Where the board may go: clear of the people and of the row at the top.
const LEFT := 218.0
const TOP := 112.0
const TOP_GAP := 14.0
const GLIDE_SECONDS := 0.3
## If the server says nothing after the train, the keys come back anyway.
const PATIENCE_SECONDS := 5.0

var orders: Orders

var _client: GameClient
var _data: MatchData
var _log: Array[String] = []
var director := Director.new()
var banter := Banter.new()
var _winner := MatchData.NOBODY
var _was_my_turn := false
var _paused := false
var _sliding: Tween
var _trade: TradeDialog
var _forced_debt: ForcedDebtDialog
var _forced_debt_key := ""
var _starter: StarterDraw
## The Christmas train, while it has the screen to itself.
var _train: TrainScene
## The server stopped the match for the train and still did not say that it goes on.
var _is_clock_stopped := false

@onready var table_view: TableView = %Table
@onready var desk: Desk = %Desk
@onready var mine: MyCard = %Mine
@onready var round_plate: RoundPlate = %Round
@onready var city: CityTags = %City
@onready var news: News = %News
@onready var people: PeopleStrip = %People
@onready var dice: DiceView = %Dice
@onready var impact: Impact = %Impact
var fare := FareScene.new()
@onready var card_layer: CardReveal = %CardLayer
@onready var more_button: MoreKey = %More
@onready var dialogs: Control = %Dialogs
@onready var result: ResultPoster = %Result
@onready var _view: Control = %View


func _ready() -> void:
	resized.connect(_lay_out)
	desk.drawer.moved.connect(_lay_out.bind(true))
	desk.drawer.pushed.connect(_stop_reading)
	table_view.space_pressed.connect(_inspect)
	people.person_pressed.connect(_open_person)
	mine.pressed.connect(func() -> void: _open_person(_data.me))
	mine.debt_tab.pressed.connect(open_dialog.bind(&"debts", null))
	desk.wants.connect(open_dialog)
	desk.last_seconds.connect(func(second: int) -> void: Sounds.play(&"tick", 1.0 + (3 - second) * 0.12))
	more_button.pressed.connect(func() -> void: open_dialog(&"more", null))
	result.done.connect(leave_requested.emit)


func setup(client: GameClient) -> void:
	_client = client
	orders = Orders.new(client)
	desk.orders = orders
	director.table = table_view.table
	director.impact = impact
	director.news = news
	director.dice = dice
	director.card_layer = card_layer
	director.fare = fare
	add_child(fare)
	move_child(fare, card_layer.get_index())
	add_child(director)
	add_child(banter)
	director.starred.connect(banter.react)
	banter.felt.connect(func(player: int, pose: StringName, line: String, seconds: float, to: int) -> void:
		if player == _data.me:
			mine.feel(pose, line, seconds, _data, to)
		else:
			people.feel(player, pose, line, seconds, _data, to))
	table_view.table.stepped.connect(func() -> void: Sounds.play(&"step", randf_range(0.9, 1.1), 0.6))


func start(data: MatchData) -> void:
	_data = data
	_winner = MatchData.NOBODY
	# At the very beginning the draw tells whose turn it is, and not a sound before it.
	_was_my_turn = _is_untouched(data) and data.is_my_turn()
	_log.clear()
	news.clear()
	desk.moment.notice("")
	_close_dialogs()
	result.hide()
	if starter_draw() != null:
		_starter.queue_free()
	_end_train()
	_is_clock_stopped = false
	Season.current = data.season
	get_tree().call_group(Season.GROUP, &"dress")
	_prepare_faces(data)
	table_view.start(data)
	desk.start(data)
	mine.start(data)
	people.start(data)
	director.start(data)
	banter.start(data)
	_lay_out()
	_refresh()


static func _prepare_faces(data: MatchData) -> void:
	var cast: Array[int] = []
	for member: Dictionary in data.members():
		cast.append(int(member["character"]))
	Cast.prepare(cast)


## Shows who was drawn to start, over a match that nobody has played yet. `is_covered` tells
## whether another thing still hides the screen.
func draw_starter(is_covered: Callable) -> void:
	if not _is_untouched(_data):
		return
	_starter = StarterDraw.create(_data)
	_starter.is_covered = is_covered
	var line := "O sorteio escolheu quem começa: %s." % _data.player_name(_data.turn())
	_log.append(line)
	_starter.done.connect(func() -> void: news.tell(line, "turn_started"))
	add_child(_starter)


static func _is_untouched(data: MatchData) -> bool:
	return int(data.view["round"]) == 1 and data.view.get("last_dice") == null


## The draw on the screen, or null.
func starter_draw() -> StarterDraw:
	return _starter if is_instance_valid(_starter) and not _starter.is_queued_for_deletion() else null


## The room changes when somebody drops, returns or votes.
func show_room(data: MatchData) -> void:
	if _data == null or data.view.is_empty():
		return
	var pause: Variant = data.room.get("pause")
	_paused = pause != null
	desk.hold(_is_held())
	desk.moment.notice("Pausa: esperando %s voltar" % data.player_name(pause["waiting_for"]) if _paused else "")
	_refresh()


func update_match(events: Array, data: MatchData) -> void:
	_data = data
	# News without any event: the show is over for everybody.
	if events.is_empty():
		_is_clock_stopped = false
	if not _paused:
		desk.moment.notice("")
	for event: Dictionary in events:
		var line := EventText.describe(event, data)
		if not line.is_empty():
			_log.append(line)
		match String(event["event"]):
			"turn_started":
				desk.forget_selection()
			"player_joined":
				_prepare_faces(data)
				people.start(data)
				banter.start(data)
			"match_finished":
				_winner = event["winner"]
				_close_dialogs()
				result.show_result(data, event)
				Music.play(Music.VICTORY)
	while _log.size() > LOG_LINES:
		_log.pop_front()
	banter.wake()
	for event: Dictionary in events:
		if event["event"] in ["gift_train_arrived", "gift_train_left"]:
			_watch_train(event)
	director.perform(events, data)
	director.remember(data)
	_refresh()


## Everything stops, here and at the server, and the whole table watches the same show.
func _watch_train(event: Dictionary) -> void:
	_end_train()
	_close_dialogs()
	impact.clear()
	card_layer.clear()
	fare.clear()
	var pieces: Array[CanvasItem] = [desk, mine, round_plate, city, news, people, dice, more_button, impact, card_layer]
	_is_clock_stopped = true
	_train = TrainScene.create(event, _data, table_view, pieces)
	add_child(_train)
	impact.wait(_train.length() * SecretAct.BEAT)
	desk.hold(true)
	_train.done.connect(func() -> void:
		_end_train()
		_refresh()
		await get_tree().create_timer(PATIENCE_SECONDS).timeout
		if _is_clock_stopped and _train == null:
			_is_clock_stopped = false
			_refresh())


func _end_train() -> void:
	if _train == null:
		return
	_train.queue_free()
	_train = null
	impact.release()
	desk.hold(_is_held())


## The show on the screen, or null.
func train_scene() -> TrainScene:
	return _train


## Nobody may play now: somebody is missing, or everybody is watching the train.
func _is_held() -> bool:
	return _paused or _train != null or _is_clock_stopped


func show_refusal(text: String) -> void:
	desk.moment.notice(text, true)
	desk.release()
	if _forced_debt != null:
		_forced_debt.release()
	Sounds.play(&"refused")


func is_showing_result() -> bool:
	return visible and _winner != MatchData.NOBODY


func close_result() -> void:
	_winner = MatchData.NOBODY
	result.hide()
	_close_dialogs()


## Trade dialog on the screen, or null.
func trade_dialog() -> TradeDialog:
	return _trade if _trade != null and _trade.is_open() else null


func open_dialog(dialog: StringName, about: Variant) -> void:
	match dialog:
		&"trade":
			_trade = TradeDialog.open(dialogs, _data, orders, TradeDialog.Mode.OFFER, about as Dictionary)
		&"sale":
			_trade = TradeDialog.open(dialogs, _data, orders, TradeDialog.Mode.SALE, {"property": about})
		&"counter":
			_trade = TradeDialog.open(dialogs, _data, orders, TradeDialog.Mode.COUNTER, {"negotiation": about})
		&"cover":
			_trade = TradeDialog.open(dialogs, _data, orders, TradeDialog.Mode.COVER, {"negotiation": about})
		&"works":
			WorksDialog.open(dialogs, _data, orders, about)
		&"permit":
			Dialogs.permit(dialogs, _data, orders, about as Dictionary)
		&"hand":
			HandDialog.open(dialogs, _data, orders)
		&"target":
			TargetDialog.open(dialogs, _data, orders, about as Dictionary)
		&"inbox":
			InboxDialog.open(dialogs, _data, orders, open_dialog)
		&"bank":
			BankDialog.open(dialogs, _data, orders, about, open_dialog)
		&"credit":
			CreditDialog.open(dialogs, _data)
		&"debts":
			DebtsDialog.open(dialogs, _data, open_dialog)
		&"pay_ahead":
			PayAheadDialog.open(dialogs, _data, orders, about)
		&"bank_sale":
			BankSaleDialog.open(dialogs, _data, orders, about)
		&"history":
			Dialogs.history(dialogs, _log)
		&"settings":
			SettingsDialog.open(dialogs)
		&"more":
			Dialogs.more(dialogs, open_dialog, _client.is_hosting())
		&"kick":
			PersonDialog.ask_to_kick(dialogs, _data, orders, about)
		&"leave":
			leave_requested.emit()
		&"bankruptcy":
			Dialogs.confirm(dialogs, "Declarar falência", "Você sai da disputa. O banco vende o que é seu e paga cada dívida na mesma proporção. Não tem volta.", "Declarar falência", orders.go_bankrupt)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel") and _winner == MatchData.NOBODY:
		get_viewport().set_input_as_handled()
		open_dialog(&"more", null)


func _process(delta: float) -> void:
	news.step_aside(impact.is_busy() or card_layer.is_busy() or fare.is_busy() or (_train != null and _train.is_alone()), delta)
	if visible and _data != null and not _data.view.is_empty():
		_aim_camera()
		desk.drawer.want(_reason_to_read())


## What is on the paper waits until everybody sees how it got there.
func _reason_to_read() -> String:
	if _winner != MatchData.NOBODY:
		return ""
	var reason := desk.reason()
	return "" if reason.begins_with("buy") and table_view.table.is_travelling(_data.turn()) else reason


## The board takes what the drawer leaves. The tools go to the sides of the row of the moment while
## there is room for both, and to a row of their own when the paper is open.
func _lay_out(glides := false) -> void:
	var free := Rect2(LEFT, TOP, size.x - LEFT - desk.drawer.room(), size.y - TOP)
	var tools_flank := free.size.x >= Desk.FLANK_LEAST
	var board := Rect2(free.position, free.size - Vector2(0, Desk.UNDER_ROW if tools_flank else Desk.UNDER_ROWS))
	_view.position = board.position
	_view.size = board.size
	desk.arrange(board, tools_flank, glides)
	table_view.place_board(board, glides)
	impact.board = board
	dice.position = (_view.size - dice.size) / 2.0
	_place_top(glides)


## The round goes over the middle of the board and gives way to what happens to the city, which
## ends, with the key of the menu, where the paper starts.
func _place_top(glides: bool) -> void:
	var end := size.x - desk.drawer.room() - more_button.size.x
	var city_end := end - TOP_GAP
	var free := city_end - city.reach() - TOP_GAP - round_plate.reach() / 2.0
	var middle := minf(_view.position.x + _view.size.x / 2.0, free)
	var places: Dictionary[Control, float] = {
		more_button: end, city: city_end - city.size.x, round_plate: middle - round_plate.size.x / 2.0}
	if _sliding != null:
		_sliding.kill()
		_sliding = null
	for item: Control in places:
		if not glides or Preferences.calm:
			item.position.x = places[item]
		elif not is_equal_approx(item.position.x, places[item]):
			if _sliding == null:
				_sliding = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_sliding.tween_property(item, "position:x", places[item], GLIDE_SECONDS)


func _open_person(player: int) -> void:
	PersonDialog.open(dialogs, _data, orders, player, open_dialog)


func _stop_reading() -> void:
	desk.forget_selection()
	_refresh()


func _inspect(space: int) -> void:
	if _winner == MatchData.NOBODY:
		desk.inspect(space)
		table_view.refresh(_data, desk.focus_space())


func _close_dialogs() -> void:
	_forced_debt = null
	_forced_debt_key = ""
	for child: Node in dialogs.get_children():
		child.queue_free()


func _forced_debt_signature() -> String:
	var debt := _data.debt()
	var parts: Array[String] = [str(debt.get("amount", 0)), str(_data.debt_creditor()), str(_data.my_cash())]
	for property: int in _data.properties_of(_data.me):
		var proceeds := _data.bank_proceeds(property)
		if proceeds != MatchData.NO_PRICE:
			parts.append("%d:%d" % [property, proceeds])
	return "|".join(parts)


func _sync_forced_debt() -> void:
	var needs_forced := _winner == MatchData.NOBODY and _data.is_my_turn() and _data.phase_kind() == "awaiting_payment" and _data.is_debt_forced()
	if needs_forced:
		var sig := _forced_debt_signature()
		if _forced_debt == null or not _forced_debt.is_open() or sig != _forced_debt_key:
			_close_dialogs()
			_forced_debt_key = sig
			_forced_debt = ForcedDebtDialog.open(dialogs, _data, orders, _is_held())
		else:
			_forced_debt.hold(_is_held())
	elif _forced_debt != null:
		if _forced_debt.is_open():
			_forced_debt.close()
		_forced_debt = null
		_forced_debt_key = ""


func _refresh() -> void:
	table_view.refresh(_data, desk.focus_space())
	desk.refresh(_data, _is_held())
	_sync_forced_debt()
	people.refresh(_data)
	mine.refresh(_data)
	banter.refresh(_data, _is_held() or _winner != MatchData.NOBODY)
	round_plate.refresh(_data, not _is_held() and _winner == MatchData.NOBODY)
	city.refresh(_data)
	_place_top(true)
	var is_tense := _winner == MatchData.NOBODY and not _is_held() and (_data.has_open_window() or _data.view.get("attack") != null)
	if _train == null:
		Music.play(_choose_music(is_tense))
	Music.set_tense(is_tense)
	if is_tense or _winner != MatchData.NOBODY:
		# There is a clock running, and nothing may be over the key that answers it.
		card_layer.clear()
	var is_mine := _data.is_my_turn() and _winner == MatchData.NOBODY
	if is_mine and not _was_my_turn and not _is_held():
		Sounds.play(&"turn")
	# Whose turn it is only makes a sound when the show is over.
	if _train == null:
		_was_my_turn = is_mine


## Chooses the soundtrack for the current public mood of the match. Never reads private rival state.
func _choose_music(is_tense: bool) -> StringName:
	if _winner != MatchData.NOBODY:
		return Music.VICTORY
	if is_tense:
		return Music.MATCH
	if _is_crisis():
		return Music.CRISIS
	if _is_endgame():
		return Music.ENDGAME
	return Music.MATCH


func _is_crisis() -> bool:
	if _data.is_jailed(_data.me):
		return true
	if _data.is_my_turn() and _data.phase_kind() == "awaiting_payment":
		return true
	for item: Dictionary in _data.city().get("events", []):
		if String(item.get("code", "")) in ["apagao", "enchente", "crise_industrial", "greve_dos_trens"]:
			return true
	return false


func _is_endgame() -> bool:
	var left: Variant = _data.view.get("time_left_ms")
	if left != null and int(left) > 0 and int(left) <= 300_000:
		return true
	if int(_data.view.get("round", 1)) >= 15:
		return true
	var players: Array = _data.view.get("players", [])
	if players.size() >= 3:
		var active := 0
		for player: Dictionary in players:
			if not player["bankrupt"]:
				active += 1
		if active <= 2:
			return true
	return false


## The camera leans toward what is being decided and rests otherwise. A space under dispute
## also gets a frame.
func _aim_camera() -> void:
	var table := table_view.table
	var disputed := MatchData.NOBODY
	var near := MatchData.NOBODY
	var closeness := 0.0
	if _winner == MatchData.NOBODY:
		var hot := _data.hot_negotiation()
		if not hot.is_empty():
			disputed = _data.space_of(hot["subject"][0])
			near = disputed
			closeness = 1.0
		elif desk.selected_space() != MatchData.NOBODY:
			near = desk.selected_space()
			closeness = 0.5
		elif _data.phase_kind() in ["awaiting_purchase", "awaiting_fare"] and not table.is_walking(_data.turn()):
			near = _data.space_of(_data.phase()["property"])
			closeness = 0.6
	table.lean_to(near, closeness)
	table.mark(disputed)
