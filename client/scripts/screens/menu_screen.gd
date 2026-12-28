class_name MenuScreen
extends Control
## First screen, made of pieces that change on their own: the places of the city (PlaceShow, fed
## by Places), what the holiday puts over them (MenuDecor), the black slab (MenuPanel), the logo (Logo), the name of the place (PlaceTag) and
## the list of what there is to do, written in `_build_verbs`. Creating or entering a room opens
## HostForm or JoinForm over the city, never another screen.

signal host_requested(player: String, room: String, ip: String, port: int, max_players: int, password: String, wants_link: bool)
signal join_requested(address: String, player: String, password: String)
signal search_requested
signal character_requested
signal settings_requested
signal credits_requested
signal news_requested
signal update_requested
signal quit_requested
## The secret code was typed here.
signal secret_typed

## Only while each one is open.
var host: HostForm
var join: JoinForm
var code := SecretCode.new()

var _host_key: VerbKey
var _join_key: VerbKey
var _news_key: VerbKey

@onready var status: Label = %Status
@onready var _verbs: VBoxContainer = %Verbs
@onready var _places: PlaceShow = %Places
@onready var _tag: PlaceTag = %Tag
@onready var _blur: Blur = %Blur
@onready var _decor: MenuDecor = %Decor


func _ready() -> void:
	%Version.text = "VERSÃO %s" % GameClient.core_version()
	visibility_changed.connect(_look_at_calendar)
	_look_at_calendar()
	_build_verbs()
	announce_news()
	_places.place_changed.connect(_tag.write)
	_tag.pressed.connect(_places.next)
	_tag.write(_places.title())
	resized.connect(_lay_out)
	_blur.hide()
	code.typed.connect(secret_typed.emit)
	add_child(code)
	_lay_out()


## Everything the menu offers, from top to bottom. A new line here is a new line there.
func _build_verbs() -> void:
	_host_key = _verb("Abrir uma sala", "plus", open_host_form, &"open", VerbKey.Rank.FIRST)
	_join_key = _verb("Entrar numa sala", "enter", open_join_form, &"open", VerbKey.Rank.SECOND)
	# The screen of the cast has a sound of its own.
	_verb("Meu personagem", "mask", character_requested.emit, MenuSounds.SILENT)
	_verb("Ajustes", "gear", settings_requested.emit, &"open")
	_news_key = _verb("Novidades", "megaphone", news_requested.emit, &"open")
	var credits := _verb("Créditos", "star", credits_requested.emit, &"open")
	credits.mouse_entered.connect(CreditsDialog.prepare)
	credits.focus_entered.connect(CreditsDialog.prepare)
	_verb("Atualizar o jogo", "sync", update_requested.emit, &"open")
	_verb("Sair", "exit", quit_requested.emit, &"back").has_line = false


## The holiday may have started since the last time here.
func _look_at_calendar() -> void:
	if visible:
		# Without a match, the calendar of this computer says which one it is.
		Season.current = GameClient.season_today()
		get_tree().call_group(Season.GROUP, &"dress")


## The version of this game brought something that nobody read here yet.
func announce_news() -> void:
	_news_key.badge = "NOVO" if Changelog.has_news() else ""


func _verb(text: String, icon: String, action: Callable, sound: StringName, rank := VerbKey.Rank.MINOR) -> VerbKey:
	var key := VerbKey.create(text, icon, action, rank)
	MenuSounds.mark(key, sound)
	_verbs.add_child(key)
	return key


func _lay_out() -> void:
	_place_form()
	# Each line stops before the torn edge, which walks to the left as it goes down.
	var top := _verbs.position.y
	for key: VerbKey in _verbs.get_children():
		var middle := (top + key.custom_minimum_size.y / 2.0) * 720.0 / maxf(size.y, 1.0)
		key.size_flags_horizontal = SIZE_SHRINK_BEGIN
		key.custom_minimum_size.x = MenuPanel.edge_at(middle) - _verbs.position.x - (22.0 if key.rank != VerbKey.Rank.MINOR else 40.0)
		top += key.custom_minimum_size.y


## Whether there is nothing over the list of the menu.
func is_bare() -> bool:
	return visible and _form() == null and not get_children().any(func(child: Node) -> bool: return child is Overlay)


## The floor trembles with the last keys of the code.
func _process(_delta: float) -> void:
	var tremor := code.tremor()
	position = Vector2(sin(Time.get_ticks_msec() * 0.09), cos(Time.get_ticks_msec() * 0.075)) * tremor if tremor > 0.2 else Vector2.ZERO
	# A little larger, so that nothing shows behind its edges.
	pivot_offset = size / 2.0
	scale = Vector2.ONE * (1.0 + 2.6 * position.length() / maxf(size.y, 1.0))


func show_status(text: String) -> void:
	_tell(text)
	var form := _form()
	if form != null:
		form.set_busy(false)


func show_rooms(rooms: Array) -> void:
	if join != null:
		join.show_rooms(rooms)


func open_host_form() -> void:
	close_form()
	host = HostForm.new()
	host.requested.connect(host_requested.emit)
	_open(host, _host_key)
	host.start()


func open_join_form() -> void:
	close_form()
	join = JoinForm.new()
	join.requested.connect(join_requested.emit)
	join.search_requested.connect(search_requested.emit)
	_open(join, _join_key)
	join.start()


func close_form() -> void:
	var form := _form()
	if form != null:
		form.queue_free()
	host = null
	join = null
	_blur.hide()
	_tag.show()
	_tell("")
	_host_key.is_open = false
	_join_key.is_open = false


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and _form() != null and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		MenuSounds.play(&"back")
		close_form()


func _form() -> RoomForm:
	return host if host != null else join as RoomForm


func _open(form: RoomForm, key: VerbKey) -> void:
	form.told.connect(_tell)
	form.close_pressed.connect(close_form)
	add_child(form)
	# The notice stays above the form.
	move_child(form, _tag.get_index() + 1)
	key.is_open = true
	_blur.show()
	_tag.hide()
	_place_form()


## In the middle of what the slab leaves free.
func _place_form() -> void:
	var form := _form()
	if form != null:
		form.position = Vector2(maxf(MenuPanel.EDGE[1].x + 50.0, (MenuPanel.EDGE[1].x + size.x - form.size.x) / 2.0), (size.y - form.size.y) / 2.0 + 22.0)


func _tell(text: String) -> void:
	status.text = text
	status.visible = not text.is_empty()
	_decor.gives_way = status.visible
