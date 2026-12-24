class_name LobbyScreen
extends Control
## Waiting room: who is here, which character each one uses and who is ready.

signal leave_requested

var _client: GameClient
var _address: String = ""
var _ready_now: bool = false

@onready var room_title: Label = %RoomTitle
@onready var address_row: HBoxContainer = %AddressRow
@onready var address_text: Label = %AddressText
@onready var copy_button: Button = %CopyButton
@onready var members: VBoxContainer = %Members
@onready var avatars: HBoxContainer = %Avatars
@onready var ready_button: Button = %ReadyButton
@onready var start_button: Button = %StartButton
@onready var leave_button: Button = %LeaveButton
@onready var status: Label = %Status


func _ready() -> void:
	copy_button.pressed.connect(_copy_address)
	leave_button.pressed.connect(leave_requested.emit)
	for index: int in Palette.AVATARS.size():
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(46, 40)
		swatch.tooltip_text = Palette.AVATAR_NAMES[index]
		for style: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Palette.avatar(index)
			box.set_corner_radius_all(6)
			if style == &"disabled":
				box.bg_color.a = 0.28
			swatch.add_theme_stylebox_override(style, box)
		avatars.add_child(swatch)


func setup(client: GameClient) -> void:
	_client = client
	ready_button.pressed.connect(func() -> void: client.set_ready(not _ready_now))
	start_button.pressed.connect(client.start_match)
	for index: int in avatars.get_child_count():
		(avatars.get_child(index) as Button).pressed.connect(client.set_avatar.bind(index))


func set_address(address: String) -> void:
	_address = address


func show_status(text: String) -> void:
	status.text = text


func show_room(data: MatchData) -> void:
	var room := data.room
	room_title.text = room["name"]
	address_row.visible = _client.is_hosting()
	address_text.text = "Sala aberta em %s" % _address
	for child: Node in members.get_children():
		members.remove_child(child)
		child.queue_free()

	var everyone_ready := true
	var taken: Array[int] = []
	for member: Dictionary in room["members"]:
		var is_host: bool = member["id"] == room["host"]
		taken.append(member["avatar"])
		if member["id"] == data.me:
			_ready_now = member["ready"]
		if not is_host and not member["ready"]:
			everyone_ready = false
		_add_member(member, is_host, member["id"] == data.me)
	for index: int in avatars.get_child_count():
		(avatars.get_child(index) as Button).disabled = index in taken

	var enough := taken.size() >= 2
	start_button.visible = data.is_host()
	start_button.disabled = not (enough and everyone_ready)
	ready_button.visible = not data.is_host()
	ready_button.text = "Ainda não estou pronto" if _ready_now else "Estou pronto"
	leave_button.text = "Encerrar sala" if _client.is_hosting() else "Sair da sala"
	if not enough:
		status.text = "Esperando mais gente. Dá para jogar com 2 a %d pessoas." % room["max_players"]
	elif not everyone_ready:
		status.text = "Falta alguém marcar que está pronto."
	else:
		status.text = "Todos prontos. O anfitrião pode começar."


func _add_member(member: Dictionary, is_host: bool, is_me: bool) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	var color := ColorRect.new()
	color.color = Palette.avatar(member["avatar"])
	color.custom_minimum_size = Vector2(22, 22)
	color.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(color)
	var who := Label.new()
	who.text = member["name"] + (" (você)" if is_me else "")
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(who)
	var state := Label.new()
	state.theme_type_variation = &"Muted"
	if not member["connected"]:
		state.text = "reconectando"
	else:
		state.text = "anfitrião" if is_host else ("pronto" if member["ready"] else "se preparando")
	line.add_child(state)
	members.add_child(line)


func _copy_address() -> void:
	DisplayServer.clipboard_set(_address)
	status.text = "Endereço copiado. Envie para seus amigos."
