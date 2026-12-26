class_name HostForm
extends RoomForm
## Opening a room on this computer.

signal requested(player: String, room: String, ip: String, port: int, max_players: int, password: String)

const LOOPBACK := "127.0.0.1"

var room_name := line("Sala do bairro", 24)
var max_players := OptionButton.new()
var password := line("", 32, "", true)
var network := OptionButton.new()


func _init() -> void:
	super()
	setup(Look.FORM, "Abrir sala", &"new_room", SIDE)
	for seats: int in range(2, LobbyScreen.SEATS + 1):
		max_players.add_item("%d pessoas" % seats, seats)
	max_players.select(max_players.item_count - 1)
	network.clip_text = true
	network.pressed.connect(_list_networks)
	_list_networks()
	body.add_theme_constant_override(&"separation", 18)
	main_key = SolidKey.create("Abrir", "play", _go)
	main_key.has_sparks = true
	body.add_child(pair(Field.create("Seu nome", "person", player_name), Field.create("Nome da sala", "home", room_name)))
	body.add_child(pair(Field.create("Vagas", "people", max_players), Field.create("Senha (opcional)", "key", password)))
	body.add_child(Field.create("Rede dos seus amigos", "network", network))
	body.add_child(gap())
	body.add_child(main_key)


func start() -> void:
	(player_name if player_name.text.is_empty() else room_name).grab_focus()


## Address of the selected network interface.
func selected_ip() -> String:
	return network.get_selected_metadata()


func _go() -> void:
	if has_name():
		set_busy(true)
		told.emit("Abrindo a sala…")
		requested.emit(player_name.text, room_name.text, selected_ip(), DEFAULT_PORT, max_players.get_selected_id(), password.text)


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
