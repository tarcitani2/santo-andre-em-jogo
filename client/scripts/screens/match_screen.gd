class_name MatchScreen
extends Control
## The table: the board around a window to the city, the papers on the right and, over the
## window, whatever is happening. What is written is always the last state received; the
## camera and the faces may lag behind it.

signal leave_requested
## The city shows only through this rectangle.
signal window_changed(area: Rect2)

const LOG_LINES := 60
const GROUND := Color("242741")

var orders: Orders

var _stage: Stage
var _client: GameClient
var _data: MatchData
var _log: Array[String] = []
var _director := Director.new()
var _winner := MatchData.NOBODY
var _was_my_turn := false
var _shot := ""
var _paused := false
var _trade: TradeDialog

@onready var ring: Ring = %Ring
@onready var desk: Desk = %Desk
@onready var tags: SceneTags = %Tags
@onready var people: PeopleStrip = %People
@onready var dice: DiceView = %Dice
@onready var impact: Impact = %Impact
@onready var card_layer: Control = %CardLayer
@onready var dialogs: Control = %Dialogs
@onready var result: ResultPoster = %Result
@onready var _view: Control = %View


func _ready() -> void:
	ring.resized.connect(_lay_out)
	ring.space_pressed.connect(_inspect)
	people.person_pressed.connect(func(player: int) -> void: Dialogs.person(dialogs, _data, orders, player, open_dialog))
	desk.wants.connect(open_dialog)
	desk.last_seconds.connect(func(second: int) -> void: Sounds.play(&"tick", 1.0 + (3 - second) * 0.12))
	result.done.connect(leave_requested.emit)


func setup(client: GameClient, stage: Stage) -> void:
	_client = client
	_stage = stage
	orders = Orders.new(client)
	desk.orders = orders
	_director.stage = stage
	_director.street = stage.street
	_director.impact = impact
	_director.tags = tags
	_director.ring = ring
	_director.dice = dice
	_director.card_layer = card_layer
	add_child(_director)
	stage.street.stepped.connect(func() -> void: Sounds.play(&"step", randf_range(0.9, 1.1), 0.6))


func start(data: MatchData) -> void:
	_data = data
	_winner = MatchData.NOBODY
	_was_my_turn = false
	_shot = ""
	_log.clear()
	tags.clear()
	_close_dialogs()
	result.hide()
	ring.start(data)
	desk.start(data)
	people.start(data)
	_director.start(data)
	_lay_out()
	_refresh()


## The room changes when somebody drops, returns or votes.
func show_room(data: MatchData) -> void:
	if _data == null or data.view.is_empty():
		return
	var pause: Variant = data.room.get("pause")
	_paused = pause != null
	desk.hold(_paused)
	tags.notice("Pausa: esperando %s voltar" % data.player_name(pause["waiting_for"]) if _paused else "")
	_refresh()


func update_match(events: Array, data: MatchData) -> void:
	_data = data
	if not _paused:
		tags.notice("")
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
	while _log.size() > LOG_LINES:
		_log.pop_front()
	_director.perform(events, data)
	_director.remember(data)
	_refresh()


func show_refusal(text: String) -> void:
	tags.notice(text, true)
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
			Dialogs.works(dialogs, _data, orders, about)
		&"permit":
			Dialogs.permit(dialogs, _data, orders, about as Dictionary)
		&"hand":
			Dialogs.hand(dialogs, _data, orders)
		&"inbox":
			Dialogs.inbox(dialogs, _data, orders, open_dialog)
		&"bank":
			Dialogs.bank(dialogs, _data, orders, about)
		&"history":
			Dialogs.history(dialogs, _log)
		&"settings":
			Dialogs.settings(dialogs)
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


func _process(_delta: float) -> void:
	if visible and _data != null and not _data.view.is_empty():
		_aim_camera()


func _draw() -> void:
	# Everything but the window, which belongs to the city.
	var hole := Rect2(ring.position + ring.window().position, ring.window().size)
	draw_rect(Rect2(0, 0, size.x, hole.position.y), GROUND)
	draw_rect(Rect2(0, hole.end.y, size.x, size.y - hole.end.y), GROUND)
	draw_rect(Rect2(0, hole.position.y, hole.position.x, hole.size.y), GROUND)
	draw_rect(Rect2(hole.end.x, hole.position.y, size.x - hole.end.x, hole.size.y), GROUND)
	draw_rect(hole.grow(1.5), Palette.INK, false, 3.0)


func _lay_out() -> void:
	var hole := ring.window()
	_view.position = ring.position + hole.position
	_view.size = hole.size
	queue_redraw()
	window_changed.emit(Rect2(_view.position, _view.size))


func _inspect(space: int) -> void:
	if _winner == MatchData.NOBODY:
		desk.inspect(space)
		ring.refresh(_data, desk.focus_space())


func _close_dialogs() -> void:
	for child: Node in dialogs.get_children():
		child.queue_free()


func _refresh() -> void:
	ring.refresh(_data, desk.focus_space())
	desk.refresh(_data, _paused)
	people.refresh(_data)
	tags.refresh(_data, desk.focus_space(), not _paused and _winner == MatchData.NOBODY)
	var mine := _data.is_my_turn() and _winner == MatchData.NOBODY
	if mine and not _was_my_turn and not _paused:
		Sounds.play(&"turn")
	_was_my_turn = mine


## One shot for each situation. It only cuts when the situation is another one.
func _aim_camera() -> void:
	var turn := _data.turn()
	var hot := _data.hot_negotiation()
	var shot := "follow %d" % turn
	var aim := _stage.follow.bind(turn)
	if _winner != MatchData.NOBODY:
		shot = "winner"
		aim = _stage.follow.bind(_winner)
	elif not hot.is_empty():
		var ids: Array[int] = [hot["owner"]]
		for offer: Dictionary in hot["offers"]:
			ids.append(offer["buyer"])
		shot = "deal %s %s" % [hot["id"], ids]
		var cast: Array[Dictionary] = []
		for id: int in ids:
			cast.append(_data.person(id))
		aim = _stage.deal.bind(_data.space_of(hot["subject"][0]), cast)
	elif _stage.street.is_walking(turn):
		pass
	elif desk.selected_space() != MatchData.NOBODY:
		shot = "lot %d" % desk.selected_space()
		aim = _stage.look_at_lot.bind(desk.selected_space(), 0.45)
	elif _data.phase_kind() == "awaiting_purchase":
		shot = "sale"
		aim = _stage.look_at_lot.bind(_data.space_of(_data.phase()["property"]), 0.3)
	if shot != _shot and not _director.is_holding_camera():
		_shot = shot
		aim.call()
