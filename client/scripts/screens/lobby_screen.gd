class_name LobbyScreen
extends Control
## Waiting room: who is here, which character each one uses and who is ready.

signal leave_requested

const FACE_SIDE := 54.0

var _client: GameClient
var _stage: Stage
var _address: String = ""
var _ready_now: bool = false
var _tags: Dictionary[int, Label] = {}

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
@onready var _tag_layer: Control = %Tags


func _ready() -> void:
	copy_button.pressed.connect(_copy_address)
	leave_button.pressed.connect(leave_requested.emit)
	for index: int in Cast.count():
		var face := Button.new()
		face.theme_type_variation = &"FaceButton"
		face.custom_minimum_size = Vector2.ONE * FACE_SIDE
		face.tooltip_text = Cast.person(index).title
		var portrait := Portrait.create(index, FACE_SIDE)
		portrait.set_anchors_preset(PRESET_FULL_RECT)
		face.add_child(portrait)
		avatars.add_child(face)


func _process(_delta: float) -> void:
	if not visible or _stage == null:
		return
	var tips := _stage.crowd_tips()
	for id: int in _tags:
		if tips.has(id):
			_tags[id].position = tips[id] - Vector2(_tags[id].size.x / 2.0, _tags[id].size.y)


func setup(client: GameClient, stage: Stage) -> void:
	_client = client
	_stage = stage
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
	address_text.text = _address
	for child: Node in members.get_children():
		members.remove_child(child)
		child.queue_free()
	for tag: Label in _tags.values():
		tag.queue_free()
	_tags.clear()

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
		var face := avatars.get_child(index) as Button
		face.disabled = index in taken
		(face.get_child(0) as Portrait).faded = face.disabled

	var enough := taken.size() >= 2
	start_button.visible = data.is_host()
	start_button.disabled = not (enough and everyone_ready)
	ready_button.visible = not data.is_host()
	ready_button.text = "Ainda não estou pronto" if _ready_now else "Estou pronto"
	ready_button.theme_type_variation = &"" if _ready_now else &"ActionButton"
	leave_button.text = "Encerrar sala" if _client.is_hosting() else "Sair da sala"
	if not enough:
		status.text = "Esperando mais gente. Dá para jogar com 2 a %d pessoas." % room["max_players"]
	elif not everyone_ready:
		status.text = "Falta alguém marcar que está pronto."
	elif data.is_host():
		status.text = "Todos prontos. Pode começar."
	else:
		status.text = "Todos prontos. O anfitrião pode começar."


func _add_member(member: Dictionary, is_host: bool, is_me: bool) -> void:
	var row := PanelContainer.new()
	row.theme_type_variation = &"RowNow" if is_me else &"Row"
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	row.add_child(line)
	var portrait := Portrait.create(member["avatar"], 36.0)
	portrait.faded = not member["connected"]
	line.add_child(portrait)
	var who := Label.new()
	who.theme_type_variation = &"StrongDark" if is_me else &"Strong"
	who.text = member["name"]
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(who)
	var state := Label.new()
	state.theme_type_variation = &"MutedDark" if is_me else &"Muted"
	if not member["connected"]:
		state.text = "reconectando"
	else:
		state.text = "anfitrião" if is_host else ("pronto" if member["ready"] else "se preparando")
	line.add_child(state)
	members.add_child(row)

	var tag := Label.new()
	tag.theme_type_variation = &"Outdoor"
	tag.text = member["name"]
	_tag_layer.add_child(tag)
	_tags[member["id"]] = tag


func _copy_address() -> void:
	DisplayServer.clipboard_set(_address)
	status.text = "Endereço copiado. Envie para seus amigos."
