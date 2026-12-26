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
## The tools only change places for a board that is clearly larger.
const WORTH_IT := 1.04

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

@onready var table_view: TableView = %Table
@onready var desk: Desk = %Desk
@onready var mine: MyCard = %Mine
@onready var round_plate: RoundPlate = %Round
@onready var city: CityTags = %City
@onready var news: News = %News
@onready var people: PeopleStrip = %People
@onready var dice: DiceView = %Dice
@onready var impact: Impact = %Impact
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
	add_child(director)
	add_child(banter)
	director.starred.connect(banter.react)
	banter.felt.connect(func(player: int, pose: StringName, line: String, seconds: float) -> void:
		if player == _data.me:
			mine.feel(pose, line, seconds)
		else:
			people.feel(player, pose, line, seconds))
	table_view.table.stepped.connect(func() -> void: Sounds.play(&"step", randf_range(0.9, 1.1), 0.6))


func start(data: MatchData) -> void:
	_data = data
	_winner = MatchData.NOBODY
	_was_my_turn = false
	_log.clear()
	news.clear()
	desk.moment.notice("")
	_close_dialogs()
	result.hide()
	Season.current = data.season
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


## The room changes when somebody drops, returns or votes.
func show_room(data: MatchData) -> void:
	if _data == null or data.view.is_empty():
		return
	var pause: Variant = data.room.get("pause")
	_paused = pause != null
	desk.hold(_paused)
	desk.moment.notice("Pausa: esperando %s voltar" % data.player_name(pause["waiting_for"]) if _paused else "")
	_refresh()


func update_match(events: Array, data: MatchData) -> void:
	_data = data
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
				Music.play(Music.MENU)
	while _log.size() > LOG_LINES:
		_log.pop_front()
	banter.wake()
	director.perform(events, data)
	director.remember(data)
	_refresh()


func show_refusal(text: String) -> void:
	desk.moment.notice(text, true)
	desk.release()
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
			BankDialog.open(dialogs, _data, orders, about)
		&"history":
			Dialogs.history(dialogs, _log)
		&"settings":
			SettingsDialog.open(dialogs)
		&"more":
			Dialogs.more(dialogs, open_dialog, _client.is_hosting())
		&"leave":
			leave_requested.emit()
		&"bankruptcy":
			Dialogs.confirm(dialogs, "Declarar falência", "Você sai da disputa. O banco vende o que é seu e paga cada dívida na mesma proporção. Não tem volta.", "Declarar falência", orders.go_bankrupt)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel") and _winner == MatchData.NOBODY:
		get_viewport().set_input_as_handled()
		open_dialog(&"more", null)


func _process(delta: float) -> void:
	news.step_aside(impact.is_busy() or card_layer.is_busy(), delta)
	if visible and _data != null and not _data.view.is_empty():
		_aim_camera()
		desk.drawer.want(_reason_to_read())


## What is on the paper waits until everybody sees how it got there.
func _reason_to_read() -> String:
	if _winner != MatchData.NOBODY:
		return ""
	var reason := desk.reason()
	return "" if reason.begins_with("buy") and table_view.table.is_travelling(_data.turn()) else reason


## The board takes what the drawer leaves. The tools go to its side when that makes it larger.
func _lay_out(glides := false) -> void:
	var free := Rect2(LEFT, TOP, size.x - LEFT - desk.drawer.room(), size.y - TOP)
	var over_rows := free.size - Vector2(0, Desk.UNDER_ROWS)
	var over_row := free.size - Vector2(Desk.TOOLS_WIDE, Desk.UNDER_ROW)
	var tools_stand := Table.width_in(over_row) > Table.width_in(over_rows) * WORTH_IT
	var board := Rect2(free.position, over_row if tools_stand else over_rows)
	_view.position = board.position
	_view.size = board.size
	desk.arrange(board, tools_stand, glides)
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
	for child: Node in dialogs.get_children():
		child.queue_free()


func _refresh() -> void:
	table_view.refresh(_data, desk.focus_space())
	desk.refresh(_data, _paused)
	people.refresh(_data)
	mine.refresh(_data)
	banter.refresh(_data, _paused or _winner != MatchData.NOBODY)
	round_plate.refresh(_data, not _paused and _winner == MatchData.NOBODY)
	city.refresh(_data)
	_place_top(true)
	var is_tense := _winner == MatchData.NOBODY and not _paused and (_data.has_open_window() or _data.view.get("attack") != null)
	Music.set_tense(is_tense)
	if is_tense or _winner != MatchData.NOBODY:
		# There is a clock running, and nothing may be over the key that answers it.
		card_layer.clear()
	var is_mine := _data.is_my_turn() and _winner == MatchData.NOBODY
	if is_mine and not _was_my_turn and not _paused:
		Sounds.play(&"turn")
	_was_my_turn = is_mine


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
		elif _data.phase_kind() == "awaiting_purchase" and not table.is_walking(_data.turn()):
			near = _data.space_of(_data.phase()["property"])
			closeness = 0.6
	table.lean_to(near, closeness)
	table.mark(disputed)
