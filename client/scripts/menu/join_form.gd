class_name JoinForm
extends RoomForm
## Entering a room by its address, or by picking one that answered in this network.

signal requested(address: String, player: String, password: String)
signal search_requested

const ROOMS_SHOWN := 4

var address := line("", 64, "10.42.0.8:40240")
var password := line("", 32, "", true)

var _typing := VBoxContainer.new()
var _picking := VBoxContainer.new()
var _rooms := VBoxContainer.new()
var _search_key: SolidKey


func _init() -> void:
	super()
	setup(Look.FORM, "Entrar na sala", &"door", SIDE)
	for page: VBoxContainer in [_typing, _picking]:
		page.size_flags_vertical = SIZE_EXPAND_FILL
		page.add_theme_constant_override(&"separation", 8)
		body.add_child(page)
	address.text_submitted.connect(_go.unbind(1))
	password.text_submitted.connect(_go.unbind(1))
	main_key = SolidKey.create("Entrar", "play", _go)
	main_key.has_sparks = true
	_search_key = SolidKey.create("Procurar salas na rede", "search", _look_around, SolidKey.Tone.PAPER)
	_typing.add_child(Field.create("Endereço da sala", "network", address))
	_typing.add_child(pair(Field.create("Seu nome", "person", player_name), Field.create("Senha (opcional)", "key", password)))
	_typing.add_child(gap())
	_typing.add_child(main_key)
	_typing.add_child(OrLine.new())
	_typing.add_child(_search_key)
	_rooms.size_flags_vertical = SIZE_EXPAND_FILL
	_rooms.add_theme_constant_override(&"separation", 10)
	_picking.add_child(_rooms)
	_picking.add_child(SolidKey.create("Procurar de novo", "search", _look_around, SolidKey.Tone.PAPER))
	_picking.add_child(SolidKey.create("Digitar o endereço", "back", _show_page.bind(_typing), SolidKey.Tone.PAPER))
	_picking.hide()


func start() -> void:
	(player_name if player_name.text.is_empty() else address).grab_focus()
	# The key says how many answered, even before somebody asks.
	search_requested.emit()


func show_rooms(rooms: Array) -> void:
	_search_key.word = "Procurar salas na rede" if rooms.is_empty() else ("1 sala nesta rede" if rooms.size() == 1 else "%d salas nesta rede" % rooms.size())
	for child: Node in _rooms.get_children():
		child.queue_free()
	for room: Dictionary in rooms.slice(0, ROOMS_SHOWN):
		var state := "%d de %d" % [int(room.get("players", 0)), int(room.get("max_players", 8))]
		if room.get("in_match", false):
			# Whoever arrives in the middle of a match gets in while there is a place.
			state += " jogando"
		_rooms.add_child(SolidKey.create("%s, %s" % [room["name"], state], "key" if room.get("has_password", false) else "enter", _pick.bind(room), SolidKey.Tone.PAPER))
	if rooms.is_empty():
		var nobody := Label.new()
		nobody.text = "Nenhuma sala respondeu nesta rede. Peça o endereço a quem abriu a sala."
		nobody.theme_type_variation = &"Strong"
		nobody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nobody.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nobody.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nobody.size_flags_vertical = SIZE_EXPAND_FILL
		_rooms.add_child(nobody)


func _look_around() -> void:
	_show_page(_picking)
	search_requested.emit()


func _pick(room: Dictionary) -> void:
	address.text = room["address"]
	_show_page(_typing)
	if room.get("has_password", false):
		password.grab_focus()
	else:
		main_key.grab_focus(true)


func _show_page(page: VBoxContainer) -> void:
	_typing.visible = page == _typing
	_picking.visible = page == _picking


func _go() -> void:
	if not has_name():
		return
	var target := address.text.strip_edges()
	if target.is_empty():
		told.emit("Cole o endereço que o anfitrião copiou.")
		address.grab_focus()
		return
	if not target.contains(":"):
		target += ":%d" % DEFAULT_PORT
	set_busy(true)
	told.emit("Conectando a %s…" % target)
	requested.emit(target, player_name.text, password.text)
