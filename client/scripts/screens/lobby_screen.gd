class_name LobbyScreen
extends Control
## The waiting room: eight places, who already has one and who is ready. Below them, three sheets:
## the invitation, how the match is won and the key that starts it.

signal leave_requested
signal character_requested(taken: Array[int])

const SEATS := 8
const MINUTES: Array[int] = [0, 30, 45, 60, 90, 120]
const WORTH_MILLIONS: Array[int] = [0, 2, 3, 4, 5, 8]
const NEIGHBORHOODS: Array[int] = [0, 1, 2, 3]
const CENTS_PER_MILLION := 100_000_000
## Of the title, at most.
const TITLE_SCALE := 0.62
const TITLE_ROOM := 700.0
const CHOICE_WIDE := 158.0

var orders: Orders
var time_goal: OptionButton
var ready_button := SolidKey.create("", "check", func() -> void: orders.set_ready(not _ready_now))
var start_button := SolidKey.create("Começar!", "", func() -> void: orders.start_match(), SolidKey.Tone.RED)

var _client: GameClient
var _data: MatchData
var _address := ""
var _ready_now := false
## How many had said they were ready, and whether the match could start.
var _ready_count := 0
var _could_start := false
var _seats: Array[CastCard] = []
var _worth_goal: OptionButton
var _neighborhood_goal: OptionButton
var _goal_rows := VBoxContainer.new()
var _goal_lines: Label

var _title: Banner
var _title_text := ""
var _leave := SolidKey.create("", "exit", leave_requested.emit, SolidKey.Tone.PAPER)
var _invitation: CardBox
## Opens the invitation for phones, and tells how the internet link is going.
var _mobile: SolidKey
var _status: Label

@onready var _cast: HBoxContainer = %Cast
@onready var _bottom: HBoxContainer = %Bottom


func _ready() -> void:
	for index: int in SEATS:
		var card := CastCard.new()
		card.change_pressed.connect(func() -> void: character_requested.emit(_taken()))
		card.kick_pressed.connect(func(player: int) -> void: orders.kick(player))
		card.seat = index
		_seats.append(card)
		_cast.add_child(card)
	MenuSounds.mark(_leave, &"back")
	_leave.set_anchors_preset(PRESET_TOP_RIGHT)
	_leave.offset_left = -266.0
	_leave.offset_top = 20.0
	_leave.offset_right = -34.0
	_leave.offset_bottom = 74.0
	add_child(_leave)
	_invitation = _sheet(0.95)
	_build_rules(_sheet(1.2))
	_build_start(_sheet(0.95))


func setup(client: GameClient) -> void:
	_client = client
	orders = Orders.new(client)
	var watch := TunnelWatch.of(client)
	watch.changed.connect(_tell_link)
	watch.failed.connect(func(code: String) -> void:
		if visible:
			show_status(Messages.of(code)))


func set_address(address: String) -> void:
	_address = address


func show_status(text: String) -> void:
	_status.text = text


## Sends the character that was just chosen, if it changed.
func send_character() -> void:
	if _data.character(_data.me) != Preferences.character:
		orders.set_character(Preferences.character)


func show_room(data: MatchData) -> void:
	_data = data
	var room := data.room
	_show_title(room["name"])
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
	_announce(members.filter(func(member: Dictionary) -> bool: return member["ready"] and member["id"] != room["host"]).size(), enough and everyone_ready)
	start_button.visible = data.is_host()
	start_button.disabled = not (enough and everyone_ready)
	ready_button.visible = not data.is_host()
	ready_button.word = "Não estou pronto" if _ready_now else "Estou pronto!"
	ready_button.icon_title = "undo" if _ready_now else "check"
	ready_button.tone = SolidKey.Tone.PAPER if _ready_now else SolidKey.Tone.GOLD
	_leave.word = "Encerrar a sala" if _client.is_hosting() else "Sair da sala"
	if not enough:
		_status.text = "Falta gente. Dá para jogar com 2 a %d pessoas." % int(room["max_players"])
	elif not everyone_ready:
		_status.text = "Falta alguém marcar que está pronto."
	elif data.is_host():
		_status.text = "Todo mundo pronto. É com você."
	else:
		_status.text = "Todo mundo pronto. O anfitrião começa."


## One more ready is worth a chime, and the last one a bigger one.
func _announce(ready_count: int, can_start: bool) -> void:
	if visible and can_start and not _could_start:
		MenuSounds.play(&"all_ready")
	elif visible and ready_count > _ready_count:
		MenuSounds.play(&"ready")
	_ready_count = ready_count
	_could_start = can_start


func _taken() -> Array[int]:
	var taken: Array[int] = []
	for member: Dictionary in _data.members():
		if member["id"] != _data.me:
			taken.append(int(member["character"]))
	return taken


func _sheet(share: float) -> CardBox:
	var card := CardBox.create()
	card.size_flags_stretch_ratio = share
	_bottom.add_child(card)
	return card


func _show_title(text: String) -> void:
	if text == _title_text:
		return
	_title_text = text
	if _title != null:
		_title.queue_free()
	_title = Banner.create(text, &"new_room")
	_title.scale = Vector2.ONE * minf(TITLE_SCALE, TITLE_ROOM / _title.size.x)
	_title.position = Vector2(34, 2)
	add_child(_title)


func _show_invitation(room: Dictionary) -> void:
	for old: Node in _invitation.body.get_children():
		_invitation.body.remove_child(old)
		old.queue_free()
	_invitation.head("Convite", Palette.CLOCK, "megaphone")
	var secret := "com senha" if room["has_password"] else "sem senha"
	if _client.is_hosting():
		_invitation.write("Mande este endereço para a turma:")
		_invitation.body.add_child(NoteBox.create("Sala %s" % secret, _address, "network"))
		var copy := SolidKey.create("Copiar endereço", "layers", _copy_address, SolidKey.Tone.PAPER)
		copy.custom_minimum_size.y = 46.0
		_mobile = SolidKey.create("Celular / QR Code", "network", _open_mobile_invite, SolidKey.Tone.GOLD)
		_mobile.custom_minimum_size.y = 46.0
		_mobile.size_flags_vertical = SIZE_EXPAND | SIZE_SHRINK_END
		_invitation.body.add_child(copy)
		_invitation.body.add_child(_mobile)
		_tell_link()
	else:
		_invitation.body.add_child(NoteBox.create("Sala %s, aberta por" % secret, _data.player_name(room["host"]) if room["host"] != null else "Ninguém", "crown"))
		_invitation.write("Quando a mesa encher, marque que está pronto.")


func _build_rules(card: CardBox) -> void:
	card.head("Vence primeiro quem…", Palette.SIGNED, "crown")
	_goal_rows.add_theme_constant_override(&"separation", 5)
	time_goal = _choice("Tiver mais patrimônio em", "history", MINUTES, "sem limite", func(value: int) -> String: return "%d min" % value)
	_worth_goal = _choice("Juntar em patrimônio", "bag", WORTH_MILLIONS, "sem meta", func(value: int) -> String: return "R$ %d mi" % value)
	_neighborhood_goal = _choice("Completar bairros", "home", NEIGHBORHOODS, "sem meta", GoalsText.neighborhoods)
	card.body.add_child(_goal_rows)
	_goal_lines = card.write("", &"Small")


func _build_start(card: CardBox) -> void:
	card.head("Partida", Palette.STRIKE, "dice")
	_status = card.write("", &"Strong")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.size_flags_vertical = SIZE_EXPAND_FILL
	for key: SolidKey in [ready_button, start_button]:
		key.custom_minimum_size.y = 74.0
		card.body.add_child(key)
	MenuSounds.mark(start_button, &"confirm")


func _choice(title: String, icon: String, values: Array[int], none: String, describe: Callable) -> OptionButton:
	var items: Array = values.map(func(value: int) -> Array: return [none if value == 0 else str(describe.call(value)), value])
	var choice := Modal.choice(items, _send_goals)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	row.add_child(IconDot.create(icon))
	var label := CardBox.words(row, title, &"Strong")
	label.size_flags_vertical = SIZE_SHRINK_CENTER
	choice.size_flags_horizontal = SIZE_FILL
	choice.custom_minimum_size.x = CHOICE_WIDE
	row.add_child(choice)
	_goal_rows.add_child(row)
	return choice


func _send_goals() -> void:
	orders.set_goals(time_goal.get_selected_id(), _worth_goal.get_selected_id() * CENTS_PER_MILLION, _neighborhood_goal.get_selected_id())


## Everybody sees the same sheet, but only the host changes it.
func _show_goals(goals: Dictionary, can_choose: bool) -> void:
	for choice: OptionButton in [time_goal, _worth_goal, _neighborhood_goal]:
		choice.disabled = not can_choose
	_goal_lines.text = "Quem ficar sozinho na mesa sempre vence." if can_choose else "O anfitrião escolhe. Ficar sozinho também vence."
	_select(time_goal, goals["time_limit_ms"], GoalsText.MINUTE_MS)
	_select(_worth_goal, goals["net_worth"], CENTS_PER_MILLION)
	_select(_neighborhood_goal, goals["neighborhoods"], 1)


func _select(choice: OptionButton, value: Variant, unit: int) -> void:
	choice.select(choice.get_item_index(0 if value == null else int(value) / unit))


func _tell_link() -> void:
	if not is_instance_valid(_mobile):
		return
	var watch := TunnelWatch.of(_client)
	if watch.is_open:
		_mobile.word = "Celular: link pronto"
	elif watch.download >= 0.0 or _client.is_tunnel_running():
		_mobile.word = "Celular: abrindo link…"
	else:
		_mobile.word = "Celular / QR Code"


func _copy_address() -> void:
	DisplayServer.clipboard_set(_address)
	_status.text = "Endereço copiado. Mande para a turma."


func _open_mobile_invite() -> void:
	MobileInviteDialog.open(self, _client, _data.room)
