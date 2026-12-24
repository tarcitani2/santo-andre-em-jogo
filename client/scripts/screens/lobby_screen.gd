class_name LobbyScreen
extends Control
## The waiting room is the poster of the cast: six places, who already has one and who is
## ready. Below it, the invitation, how the match is won and the key that starts it.

signal leave_requested
signal character_requested(taken: Array[int])

const SEATS := 6
const MINUTES: Array[int] = [0, 30, 45, 60, 90, 120]
const WORTH_MILLIONS: Array[int] = [0, 8, 10, 15, 20]
const NEIGHBORHOODS: Array[int] = [0, 1, 2, 3]
const CENTS_PER_MILLION := 100_000_000

var orders: Orders
var time_goal: OptionButton

var _client: GameClient
var _data: MatchData
var _address := ""
var _ready_now := false
var _seats: Array[CastCard] = []
var _worth_goal: OptionButton
var _neighborhood_goal: OptionButton
var _goal_grid: GridContainer
var _goal_lines: Label

@onready var room_title: Label = %RoomTitle
@onready var ready_button: Button = %ReadyButton
@onready var start_button: Button = %StartButton
@onready var leave_button: Button = %LeaveButton
@onready var status: Label = %Status
@onready var _cast: HBoxContainer = %Cast
@onready var _invitation: Paper = %Invitation
@onready var _rules: Paper = %Rules


func _ready() -> void:
	for index: int in SEATS:
		var card := CastCard.new()
		card.change_pressed.connect(func() -> void: character_requested.emit(_taken_colors()))
		card.seat = index
		_seats.append(card)
		_cast.add_child(card)
	leave_button.pressed.connect(leave_requested.emit)
	_build_rules()


func setup(client: GameClient) -> void:
	_client = client
	orders = Orders.new(client)
	ready_button.pressed.connect(func() -> void: orders.set_ready(not _ready_now))
	start_button.pressed.connect(orders.start_match)


func set_address(address: String) -> void:
	_address = address


func show_status(text: String) -> void:
	status.text = text


## Sends the character that was just changed, if anything did.
func send_character() -> void:
	var member := _data.member(_data.me)
	if not _data.look(_data.me).equals(Preferences.look):
		orders.set_appearance(Preferences.look)
	if int(member.get("color", -1)) != Preferences.color:
		orders.set_color(Preferences.color)


func show_room(data: MatchData) -> void:
	_data = data
	var room := data.room
	room_title.text = room["name"]
	_show_invitation(room)
	_show_goals(room["goals"], data.is_host())
	var members := data.members()
	var everyone_ready := true
	for index: int in SEATS:
		if index < members.size():
			var member: Dictionary = members[index]
			var is_host: bool = member["id"] == room["host"]
			if member["id"] == data.me:
				_ready_now = member["ready"]
			if not is_host and not member["ready"]:
				everyone_ready = false
			_seats[index].show_member(data, member, is_host)
		else:
			_seats[index].show_empty(index < int(room["max_players"]))
	var enough := members.size() >= 2
	start_button.visible = data.is_host()
	start_button.disabled = not (enough and everyone_ready)
	ready_button.visible = not data.is_host()
	ready_button.text = "Ainda não estou pronto" if _ready_now else "Estou pronto"
	ready_button.theme_type_variation = &"QuietButton" if _ready_now else &"ActionButton"
	leave_button.text = "Encerrar a sala" if _client.is_hosting() else "Sair da sala"
	if not enough:
		status.text = "Falta gente. Dá para jogar com 2 a %d pessoas." % int(room["max_players"])
	elif not everyone_ready:
		status.text = "Falta alguém marcar que está pronto."
	elif data.is_host():
		status.text = "Todo mundo pronto. É com você."
	else:
		status.text = "Todo mundo pronto. O anfitrião começa."


func _taken_colors() -> Array[int]:
	var taken: Array[int] = []
	for member: Dictionary in _data.members():
		if member["id"] != _data.me:
			taken.append(int(member["color"]))
	return taken


func _show_invitation(room: Dictionary) -> void:
	_invitation.clear()
	_invitation.tab_text = "Convite"
	_invitation.tab_note = "Com senha" if room["has_password"] else "Sem senha"
	if _client.is_hosting():
		_invitation.write("Mande este endereço para a turma:", &"Small")
		_invitation.write(_address, &"Heading")
		_invitation.button("Copiar endereço", _copy_address)
	else:
		_invitation.write("Anfitrião", &"Small")
		_invitation.write(_data.player_name(room["host"]) if room["host"] != null else "Ninguém", &"Heading")
		_invitation.write("Quando a mesa encher, marque que está pronto.")


func _build_rules() -> void:
	_rules.tab_text = "Vence primeiro quem…"
	_goal_grid = GridContainer.new()
	_goal_grid.columns = 2
	_goal_grid.add_theme_constant_override("h_separation", 12)
	_goal_grid.add_theme_constant_override("v_separation", 6)
	time_goal = _choice("Tiver mais patrimônio em", MINUTES, "sem limite", func(value: int) -> String: return "%d min" % value)
	_worth_goal = _choice("Juntar em patrimônio", WORTH_MILLIONS, "sem meta", func(value: int) -> String: return "R$ %d mi" % value)
	_neighborhood_goal = _choice("Completar bairros", NEIGHBORHOODS, "sem meta", GoalsText.neighborhoods)
	_rules.put(_goal_grid)
	_goal_lines = _rules.write("")


func _choice(title: String, values: Array[int], none: String, describe: Callable) -> OptionButton:
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	_goal_grid.add_child(label)
	var choice := OptionButton.new()
	choice.custom_minimum_size.x = 138.0
	for value: int in values:
		choice.add_item(none if value == 0 else str(describe.call(value)), value)
	choice.item_selected.connect(_send_goals.unbind(1))
	_goal_grid.add_child(choice)
	return choice


func _send_goals() -> void:
	orders.set_goals(time_goal.get_selected_id(), _worth_goal.get_selected_id() * CENTS_PER_MILLION, _neighborhood_goal.get_selected_id())


## The host sees choices and everyone else reads the result of them.
func _show_goals(goals: Dictionary, can_choose: bool) -> void:
	_goal_grid.visible = can_choose
	_goal_lines.text = "Quem ficar sozinho na mesa sempre vence." if can_choose else "\n".join(GoalsText.lines(goals))
	_goal_lines.theme_type_variation = &"Small" if can_choose else &"Label"
	_select(time_goal, goals["time_limit_ms"], GoalsText.MINUTE_MS)
	_select(_worth_goal, goals["net_worth"], CENTS_PER_MILLION)
	_select(_neighborhood_goal, goals["neighborhoods"], 1)


func _select(choice: OptionButton, value: Variant, unit: int) -> void:
	choice.select(choice.get_item_index(0 if value == null else int(value) / unit))


func _copy_address() -> void:
	DisplayServer.clipboard_set(_address)
	status.text = "Endereço copiado. Mande para a turma."
