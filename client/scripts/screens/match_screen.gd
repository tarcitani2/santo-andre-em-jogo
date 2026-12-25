class_name MatchScreen
extends Control
## The match: the board on the table in 3D, everything else flat around it. Each piece has a
## place of its own in the scene and nothing else may enter it: turn, round and city at the top,
## people on the left, papers on the right, the row of the moment and the tools at the foot. Only
## a face or a card may cover the board, one at a time, and the news leave while they do. What is written is always the last state received; the camera and the faces may
## lag behind it.

signal leave_requested

const LOG_LINES := 60

var orders: Orders

var _client: GameClient
var _data: MatchData
var _log: Array[String] = []
var director := Director.new()
var _winner := MatchData.NOBODY
var _was_my_turn := false
var _paused := false
var _trade: TradeDialog

@onready var table_view: TableView = %Table
@onready var desk: Desk = %Desk
@onready var turn: TurnPlate = %Turn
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
	_view.resized.connect(_lay_out)
	table_view.space_pressed.connect(_inspect)
	people.person_pressed.connect(func(player: int) -> void: PersonDialog.open(dialogs, _data, orders, player, open_dialog))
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
	table_view.start(data)
	desk.start(data)
	people.start(data)
	director.start(data)
	_lay_out()
	_refresh()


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
			"match_finished":
				_winner = event["winner"]
				_close_dialogs()
				result.show_result(data, event)
				Music.play(Music.MENU)
	while _log.size() > LOG_LINES:
		_log.pop_front()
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
			Dialogs.confirm(dialogs, "Declarar falência", "Você sai da disputa e devolve tudo ao banco. Não tem volta.", "Declarar falência", orders.go_bankrupt)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel") and _winner == MatchData.NOBODY:
		get_viewport().set_input_as_handled()
		open_dialog(&"more", null)


func _process(delta: float) -> void:
	news.step_aside(impact.is_busy() or card_layer.is_busy(), delta)
	if visible and _data != null and not _data.view.is_empty():
		_aim_camera()


func _lay_out() -> void:
	table_view.board_area = Rect2(_view.position, _view.size)
	dice.position = (_view.size - dice.size) / 2.0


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
	turn.refresh(_data)
	round_plate.refresh(_data, not _paused and _winner == MatchData.NOBODY)
	city.refresh(_data)
	Music.set_tense(_winner == MatchData.NOBODY and not _paused and (_data.has_open_window() or _data.view.get("attack") != null))
	var mine := _data.is_my_turn() and _winner == MatchData.NOBODY
	if mine and not _was_my_turn and not _paused:
		Sounds.play(&"turn")
	_was_my_turn = mine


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
