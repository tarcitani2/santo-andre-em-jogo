class_name MenuScreen
extends Control
## First screen: the city passing by, my character waiting and what there is to do. Creating or
## entering a room opens one form beside the menu, never another screen.

signal host_requested(player: String, room: String, ip: String, port: int, max_players: int, password: String)
signal join_requested(address: String, player: String, password: String)
signal search_requested
signal character_requested
signal settings_requested
signal quit_requested

const DEFAULT_PORT := 40240
const LOOPBACK := "127.0.0.1"
## What the plate on the corner says about each stop of the tour.
const PLACES: Dictionary[String, Array] = {
	"paranapiacaba": ["Paranapiacaba", "Vila de madeira, trem inglês e neblina."],
	"vila_luzita": ["Vila Luzita", "O terminal que leva a zona sul inteira."],
	"capuava": ["Parque Capuava", "Torre, esfera e vapor do polo."],
	"utinga": ["Utinga", "Estação, moinho e sobrado colado na calçada."],
	"santa_teresinha": ["Santa Teresinha", "Igreja larga, praça redonda, palmeira alta."],
	"centro": ["Centro", "O calçadão da Oliveira Lima não descansa."],
	"vila_assuncao": ["Vila Assunção", "A Matriz cor-de-rosa manda na paisagem."],
	"jardim": ["Jardim", "Figueiras na calçada, varanda em cima."],
}

var stage: Stage

var player_name: LineEdit
var room_name: LineEdit
var max_players: SpinBox
var host_password: LineEdit
var network: OptionButton
var host_button: Button
var address: LineEdit
var join_password: LineEdit
var join_button: Button

var _rooms: VBoxContainer
var _stop := ""
var _host_key: VerbKey
var _join_key: VerbKey

@onready var status: Label = %Status
@onready var sheet: Paper = %Sheet
@onready var model: Model = %Model
@onready var _verbs: VBoxContainer = %Verbs
@onready var _place: PlacePlate = %Place


func _ready() -> void:
	%Version.text = "Versão %s. Valores do jogo ainda em teste." % GameClient.core_version()
	_host_key = VerbKey.create("Abrir uma sala", open_host_form)
	_join_key = VerbKey.create("Entrar numa sala", open_join_form)
	for key: VerbKey in [_host_key, _join_key, VerbKey.create("Meu personagem", character_requested.emit),
			VerbKey.create("Ajustes", settings_requested.emit), VerbKey.create("Sair", quit_requested.emit)]:
		_verbs.add_child(key)
	(%ModelKey as Button).pressed.connect(character_requested.emit)
	resized.connect(_lay_out)
	_lay_out()
	sheet.hide()


func _lay_out() -> void:
	sheet.tallest = size.y - sheet.position.y - 40.0


func _process(_delta: float) -> void:
	if visible and stage != null and stage.tour_stop() != _stop:
		_stop = stage.tour_stop()
		if PLACES.has(_stop):
			_place.show_place(_stop, PLACES[_stop][0], PLACES[_stop][1])


func show_me() -> void:
	model.look = Preferences.look
	model.color = Palette.person(Preferences.color)


func show_status(text: String) -> void:
	status.text = text
	status.visible = not text.is_empty()
	_set_busy(false)


func show_rooms(rooms: Array) -> void:
	if not is_instance_valid(_rooms):
		return
	for child: Node in _rooms.get_children():
		child.queue_free()
	for room: Dictionary in rooms:
		var key := Button.new()
		key.theme_type_variation = &"LineButton"
		key.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var state := "em partida" if room.get("in_match", false) else "%d de %d" % [int(room.get("players", 0)), int(room.get("max_players", 6))]
		key.text = "%s, %s%s" % [room["name"], state, ", com senha" if room.get("has_password", false) else ""]
		key.pressed.connect(func() -> void:
			address.text = room["address"]
			(join_password if room.get("has_password", false) else player_name).grab_focus())
		_rooms.add_child(key)
	if rooms.is_empty():
		var nobody := Label.new()
		nobody.theme_type_variation = &"Small"
		nobody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nobody.text = "Nenhuma sala apareceu nesta rede. Peça o endereço ao anfitrião."
		_rooms.add_child(nobody)


func open_host_form() -> void:
	_open("Contrato da sala", _host_key)
	player_name = _field("Seu nome", Preferences.player_name, 16)
	room_name = _field("Nome da sala", "Sala do bairro", 24)
	max_players = SpinBox.new()
	max_players.min_value = 2
	max_players.max_value = 6
	max_players.value = 6
	max_players.suffix = "pessoas"
	_label("Vagas na mesa")
	sheet.put(max_players)
	host_password = _field("Senha, se quiser", "", 32)
	host_password.secret = true
	_label("Rede dos seus amigos")
	network = OptionButton.new()
	network.clip_text = true
	network.pressed.connect(_list_networks)
	sheet.put(network)
	_list_networks()
	host_button = sheet.button("Abrir a sala", _host, &"ActionButton")
	player_name.grab_focus()


func open_join_form() -> void:
	_open("Convite", _join_key)
	player_name = _field("Seu nome", Preferences.player_name, 16)
	_label("Salas nesta rede")
	_rooms = VBoxContainer.new()
	sheet.put(_rooms)
	show_rooms([])
	sheet.button("Procurar de novo", search_requested.emit)
	address = _field("Endereço da sala", "", 64)
	address.placeholder_text = "10.42.0.8:40240"
	address.text_submitted.connect(_join.unbind(1))
	join_password = _field("Senha, se tiver", "", 32)
	join_password.secret = true
	join_button = sheet.button("Entrar", _join, &"ActionButton")
	(player_name if player_name.text.is_empty() else address).grab_focus()
	search_requested.emit()


func close_form() -> void:
	sheet.hide()
	sheet.clear()
	_host_key.is_open = false
	_join_key.is_open = false


## Address of the selected network interface.
func selected_ip() -> String:
	return network.get_selected_metadata()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and sheet.visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close_form()


func _open(title: String, key: VerbKey) -> void:
	close_form()
	show_status("")
	key.is_open = true
	sheet.tab_text = title
	sheet.show()


func _label(text: String) -> void:
	sheet.write(text, &"Small")


func _field(title: String, value: String, longest: int) -> LineEdit:
	_label(title)
	var field := LineEdit.new()
	field.text = value
	field.max_length = longest
	sheet.put(field)
	return field


func _list_networks() -> void:
	var previous: Variant = network.get_selected_metadata() if network.item_count > 0 else null
	network.clear()
	for interface: Dictionary in IP.get_local_interfaces():
		for ip: String in interface["addresses"]:
			# Only usable IPv4 addresses. 169.254 means that the adapter has no network.
			if ip.count(".") == 3 and ip != LOOPBACK and not ip.begins_with("169.254."):
				_add_network("%s (%s)" % [interface["friendly"], ip], ip)
	_add_network("Só este computador", LOOPBACK)
	for index: int in network.item_count:
		if network.get_item_metadata(index) == previous:
			network.select(index)


func _add_network(caption: String, ip: String) -> void:
	network.add_item(caption)
	network.set_item_metadata(network.item_count - 1, ip)


func _host() -> void:
	if not _check_name():
		return
	_set_busy(true)
	status.text = "Abrindo a sala…"
	status.show()
	host_requested.emit(player_name.text, room_name.text, selected_ip(), DEFAULT_PORT, int(max_players.value), host_password.text)


func _join() -> void:
	if not _check_name():
		return
	var target := address.text.strip_edges()
	if target.is_empty():
		show_status("Cole o endereço que o anfitrião copiou.")
		return
	if not target.contains(":"):
		target += ":%d" % DEFAULT_PORT
	_set_busy(true)
	status.text = "Conectando a %s…" % target
	status.show()
	join_requested.emit(target, player_name.text, join_password.text)


func _check_name() -> bool:
	if player_name.text.strip_edges().is_empty():
		show_status("Diga primeiro como a mesa vai chamar você.")
		player_name.grab_focus()
		return false
	Preferences.player_name = player_name.text.strip_edges()
	Preferences.save()
	return true


func _set_busy(busy: bool) -> void:
	for key: Button in [host_button, join_button]:
		if is_instance_valid(key):
			key.disabled = busy
