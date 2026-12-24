class_name MenuScreen
extends Control
## First screen: create a room on this computer or join one by address.

signal host_requested(
	player: String, room: String, ip: String, port: int, max_players: int, password: String
)
signal join_requested(address: String, player: String, password: String)
signal settings_requested
signal quit_requested

const DEFAULT_PORT := 40240
const LOOPBACK := "127.0.0.1"

@onready var player_name: LineEdit = %PlayerName
@onready var room_name: LineEdit = %RoomName
@onready var max_players: SpinBox = %MaxPlayers
@onready var host_password: LineEdit = %HostPassword
@onready var network: OptionButton = %Network
@onready var host_button: Button = %HostButton
@onready var address: LineEdit = %Address
@onready var join_password: LineEdit = %JoinPassword
@onready var join_button: Button = %JoinButton
@onready var status: Label = %Status
@onready var _host_form: VBoxContainer = %Host
@onready var _join_form: VBoxContainer = %Join
@onready var _host_tab: Button = %HostTab
@onready var _join_tab: Button = %JoinTab


func _ready() -> void:
	%Version.text = "Versão %s, com regras e valores provisórios" % GameClient.core_version()
	%SettingsButton.pressed.connect(settings_requested.emit)
	%QuitButton.pressed.connect(quit_requested.emit)
	_host_tab.pressed.connect(_choose.bind(true))
	_join_tab.pressed.connect(_choose.bind(false))
	player_name.text = Preferences.player_name
	host_button.pressed.connect(_host)
	join_button.pressed.connect(_join)
	address.text_submitted.connect(_join.unbind(1))
	network.pressed.connect(_list_networks)
	_list_networks()
	player_name.grab_focus()


func show_status(text: String) -> void:
	status.text = text
	_set_busy(false)


## One thing at a time: either create a room or enter one.
func _choose(hosting: bool) -> void:
	_host_form.visible = hosting
	_join_form.visible = not hosting
	_host_tab.set_pressed_no_signal(hosting)
	_join_tab.set_pressed_no_signal(not hosting)
	status.text = ""
	if not hosting:
		address.grab_focus()


## Address of the selected network interface.
func selected_ip() -> String:
	return network.get_selected_metadata()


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
	host_requested.emit(
		player_name.text, room_name.text, selected_ip(), DEFAULT_PORT,
		int(max_players.value), host_password.text
	)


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
	host_button.disabled = busy
	join_button.disabled = busy
