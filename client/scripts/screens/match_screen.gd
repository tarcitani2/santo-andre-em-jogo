class_name MatchScreen
extends Control
## The match: board, private balance, whose turn it is and the public disputes.

signal leave_requested

const LOG_LINES := 5

var _client: GameClient
var _data: MatchData
var _log: Array[String] = []
var _main_action: Callable
var _second_action: Callable
var _winner: int = MatchData.NOBODY

@onready var board: BoardView = %Board
@onready var cash: Label = %Cash
@onready var players: VBoxContainer = %Players
@onready var log_text: Label = %Log
@onready var turn_text: Label = %Turn
@onready var notice: Label = %Notice
@onready var main_button: Button = %MainAction
@onready var second_button: Button = %SecondAction
@onready var offer_button: Button = %OfferButton
@onready var negotiations: NegotiationPanel = %Negotiations
@onready var offer_dialog: OfferDialog = %OfferDialog
@onready var leave_button: Button = %LeaveButton


func _ready() -> void:
	visibility_changed.connect(_sync_board)
	_sync_board()
	main_button.pressed.connect(func() -> void: _run(_main_action))
	second_button.pressed.connect(func() -> void: _run(_second_action))
	leave_button.pressed.connect(leave_requested.emit)
	offer_button.pressed.connect(func() -> void: offer_dialog.open_new(_data))
	offer_dialog.submitted.connect(_send_offer)


func setup(client: GameClient) -> void:
	_client = client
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
	_log.clear()
	offer_dialog.hide()
	board.build(data)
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
	for event: Dictionary in events:
		var line := EventText.describe(event, data)
		if not line.is_empty():
			_log.append(line)
		match String(event["event"]):
			"dice_rolled":
				board.walk(event["player"], event["from"], event["to"])
			"match_finished":
				_winner = event["winner"]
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


func _sync_board() -> void:
	board.visible = visible
	board.process_mode = PROCESS_MODE_INHERIT if visible else PROCESS_MODE_DISABLED


func _refresh() -> void:
	board.refresh(_data)
	negotiations.show_view(_data)
	cash.text = GameClient.format_money(_data.my_cash())
	log_text.text = "\n".join(_log)
	offer_button.disabled = _winner != MatchData.NOBODY or not _can_make_offer()
	_refresh_players()
	_refresh_turn()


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
		var id: int = player["id"]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var color := ColorRect.new()
		color.color = _data.player_color(id)
		color.custom_minimum_size = Vector2(18, 18)
		color.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(color)
		var who := Label.new()
		who.text = _data.player_name(id)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(who)
		var state := Label.new()
		state.theme_type_variation = &"Muted"
		var count := _data.properties_of(id).size()
		if player["bankrupt"]:
			state.text = "faliu"
		elif not _data.member(id).get("connected", false):
			state.text = "desconectado"
		else:
			state.text = "1 rua" if count == 1 else "%d ruas" % count
		line.add_child(state)
		players.add_child(line)


func _refresh_turn() -> void:
	if _winner != MatchData.NOBODY:
		turn_text.text = "%s venceu a partida!" % _data.player_name(_winner)
		leave_button.text = "Voltar para a sala"
		_set_actions("", Callable(), "", Callable())
		return
	leave_button.text = "Sair da partida"
	var pause: Variant = _data.room.get("pause")
	if pause != null:
		turn_text.text = "Pausa: esperando %s voltar" % _data.player_name(pause["waiting_for"])
		_set_actions("", Callable(), "", Callable())
		return
	var name_now := _data.player_name(_data.turn())
	turn_text.text = "Sua vez" if _data.is_my_turn() else "Vez de %s" % name_now
	if not _data.is_my_turn():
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
			var caption := "Comprar %s por %s" % [_data.property_name(property), GameClient.format_money(price)]
			_set_actions(caption, _client.buy_property, "Deixar no banco", _client.decline_purchase)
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


func _set_actions(main_text: String, main: Callable, second_text: String, second: Callable) -> void:
	_main_action = main
	_second_action = second
	main_button.text = main_text
	second_button.text = second_text
	main_button.visible = main.is_valid()
	second_button.visible = second.is_valid()
	main_button.disabled = false
	second_button.disabled = false


## Blocks double clicks until the server answers with an update or a refusal.
func _run(action: Callable) -> void:
	if action.is_valid():
		main_button.disabled = true
		second_button.disabled = true
		action.call()


func _send_offer(context: Dictionary, wanted: Array[int], amount: int, offered: Array[int]) -> void:
	var gives := PackedInt32Array(offered)
	var asks := PackedInt32Array(wanted)
	if context.is_empty():
		_client.publish_offer(_data.owner_of(wanted[0]), amount, gives, asks)
	elif context["stage"]["stage"] == "open":
		var version: int = context["offers"][0]["version"]
		_client.counter_offer(context["id"], version, amount, gives, asks)
	else:
		_client.intervene(context["id"], amount, gives, asks)
