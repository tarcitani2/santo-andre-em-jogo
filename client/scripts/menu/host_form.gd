class_name HostForm
extends RoomForm
## Opening a room on this computer. The network is the one that has internet, unless the host once
## picked another by hand.

signal requested(player: String, room: String, ip: String, port: int, max_players: int, password: String, wants_link: bool)

const LOOPBACK := "127.0.0.1"

var room_name := line("Sala do bairro", 24)
var max_players := OptionButton.new()
var password := line("", 32, "", true)
var network := OptionButton.new()
var internet_link := OptionButton.new()

## The host already heard that a room on the internet needs a password.
var _is_warned := false


func _init() -> void:
	super()
	setup(Look.FORM, "Abrir sala", &"new_room", SIDE)
	for seats: int in range(2, LobbyScreen.SEATS + 1):
		max_players.add_item("%d pessoas" % seats, seats)
	max_players.select(max_players.item_count - 1)
	network.clip_text = true
	network.fit_to_longest_item = false
	network.pressed.connect(_list_networks)
	network.item_selected.connect(_remember_network)
	internet_link.clip_text = true
	for choice: String in ["Só se eu pedir", "Já ao abrir"]:
		internet_link.add_item(choice)
	internet_link.select(int(Preferences.internet_link))
	_list_networks()
	body.add_theme_constant_override(&"separation", 18)
	main_key = SolidKey.create("Abrir", "play", _go)
	main_key.has_sparks = true
	body.add_child(pair(Field.create("Seu nome", "person", player_name), Field.create("Nome da sala", "home", room_name)))
	body.add_child(pair(Field.create("Vagas", "people", max_players), Field.create("Senha (opcional)", "key", password)))
	body.add_child(pair(Field.create("Rede dos seus amigos", "network", network), Field.create("Link da internet", "megaphone", internet_link)))
	body.add_child(gap())
	body.add_child(main_key)


func start() -> void:
	(player_name if player_name.text.is_empty() else room_name).grab_focus()


## Address of the selected network interface.
func selected_ip() -> String:
	return network.get_selected_metadata()


func _go() -> void:
	if has_name():
		var wants_link := internet_link.selected == 1
		if wants_link and password.text.is_empty() and not _is_warned:
			_is_warned = true
			told.emit("Com link da internet, use uma senha comprida. Para abrir sem senha, clique de novo.")
			password.grab_focus()
			return
		Preferences.internet_link = wants_link
		Preferences.save()
		set_busy(true)
		told.emit("Abrindo a sala…")
		requested.emit(player_name.text, room_name.text, selected_ip(), DEFAULT_PORT, max_players.get_selected_id(), password.text, wants_link)


func _list_networks() -> void:
	var wanted: Variant = network.get_selected_metadata() if network.item_count > 0 else null
	var with_internet := GameClient.internet_ip()
	var is_first := wanted == null
	network.clear()
	for interface: Dictionary in IP.get_local_interfaces():
		for ip: String in interface["addresses"]:
			# Only usable IPv4 addresses. 169.254 means that the adapter has no network.
			if ip.count(".") == 3 and ip != LOOPBACK and not ip.begins_with("169.254."):
				_add_network("%s (%s)" % [interface["friendly"], ip], ip)
				if is_first and (wanted == null and ip == with_internet or interface["friendly"] == Preferences.network):
					wanted = ip
	_add_network("Só este computador", LOOPBACK)
	for index: int in network.item_count:
		if network.get_item_metadata(index) == wanted:
			network.select(index)


## Only a choice that the game would not make is worth remembering.
func _remember_network(index: int) -> void:
	var ip := selected_ip()
	var caption := network.get_item_text(index)
	Preferences.network = "" if ip in [LOOPBACK, GameClient.internet_ip()] else caption.left(caption.rfind(" ("))


func _add_network(caption: String, ip: String) -> void:
	network.add_item(caption)
	network.set_item_metadata(network.item_count - 1, ip)
