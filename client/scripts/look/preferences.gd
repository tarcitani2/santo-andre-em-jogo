class_name Preferences
extends RefCounted
## Choices of this computer only. They never reach the server.

enum Screen { WINDOW, BORDERLESS, EXCLUSIVE }

const FILE := "user://preferences.cfg"
const SECTION := "local"
## What is written in the file, with the value of a new computer.
const DEFAULTS: Dictionary[StringName, Variant] = {
	&"screen": Screen.WINDOW, &"window_size": Vector2i.ZERO, &"monitor": -1, &"vsync": true, &"frame_limit": 0,
	&"table_sharpness": 1.0, &"table_smoothing": Viewport.MSAA_4X,
	&"volume": 0.7, &"music_volume": 0.7, &"menu_volume": 1.0, &"effects_volume": 1.0, &"own_sounds": false,
	&"calm": false, &"banter": true, &"player_name": "", &"language": Lines.LIGHT, &"character": -1, &"network": "", &"internet_link": false, &"meeting_key": "", &"secret_cast": false, &"seen_version": "",
}
## What "Restaurar" brings back. The name and the character are not settings.
const PICTURE: Array[StringName] = [&"screen", &"window_size", &"monitor", &"vsync", &"frame_limit", &"table_sharpness", &"table_smoothing"]
const SOUND: Array[StringName] = [&"volume", &"music_volume", &"menu_volume", &"effects_volume", &"own_sounds"]
const GAME: Array[StringName] = [&"calm", &"banter", &"language"]
const MENU_BUS := &"Menus"
const EFFECTS_BUS := &"Efeitos"
const MUSIC_BUS := &"Trilha"

static var screen := Screen.WINDOW
## Zero while nobody chose one: the window opens as the project says.
static var window_size := Vector2i.ZERO
## Below zero while nobody chose one: the game stays where Windows opened it.
static var monitor := -1
static var vsync := true
## Zero means no limit.
static var frame_limit := 0
## Pixels of the 3D table for each pixel of the screen.
static var table_sharpness := 1.0
static var table_smoothing := Viewport.MSAA_4X
static var volume := 0.7
static var music_volume := 0.7
static var menu_volume := 1.0
static var effects_volume := 1.0
## Menu sounds that this person put in sounds/local/, instead of those of the game.
static var own_sounds := false
## Fewer camera moves and gestures.
static var calm := false
## The small faces talk to each other.
static var banter := true
static var player_name := ""
## Strength of what the characters shout here. See Lines.
static var language := Lines.LIGHT
static var character := -1
## Name of the network that the host picked by hand. Empty while the game chooses.
static var network := ""
## Whether a room asks for its internet link as soon as it opens.
static var internet_link := false
## Secret of this computer in the meeting point. Its link for phones comes from here, and that is
## why it is always the same.
static var meeting_key := ""
## Somebody typed the code of the menu here. See SecretCode.
static var secret_cast := false
## The last version whose news were read here. See Changelog.
static var seen_version := ""
## Automated runs neither read nor change what the person chose.
static var frozen := false


static func restore() -> void:
	if frozen:
		# Every run asks for the first one and the room deals them in order.
		character = 0
		return
	var file := ConfigFile.new()
	if file.load(FILE) == OK:
		for key: StringName in DEFAULTS:
			var value: Variant = file.get_value(SECTION, key, DEFAULTS[key])
			# A file edited by hand may bring anything.
			if typeof(value) == typeof(DEFAULTS[key]):
				_write(key, value)
		# Files from before there were three kinds of screen.
		if not file.has_section_key(SECTION, "screen") and file.get_value(SECTION, "fullscreen", false) == true:
			screen = Screen.BORDERLESS
	# Nobody starts without a face.
	if not Cast.is_open(character):
		character = randi() % Cast.open_count()


static func save() -> void:
	if frozen:
		return
	var file := ConfigFile.new()
	for key: StringName in DEFAULTS:
		file.set_value(SECTION, key, _read(key))
	file.save(FILE)


static func reset(keys: Array[StringName]) -> void:
	for key: StringName in keys:
		_write(key, DEFAULTS[key])


static func apply(window: Window) -> void:
	apply_sound()
	if not frozen:
		apply_picture(window)


static func apply_sound() -> void:
	AudioServer.set_bus_volume_linear(0, volume)
	for bus: Array in [[MENU_BUS, menu_volume], [EFFECTS_BUS, effects_volume], [MUSIC_BUS, music_volume]]:
		var index := AudioServer.get_bus_index(bus[0])
		if index >= 0:
			AudioServer.set_bus_volume_linear(index, bus[1])


static func apply_picture(window: Window) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = frame_limit
	var target := window.current_screen if monitor < 0 else mini(monitor, DisplayServer.get_screen_count() - 1)
	var wanted: Window.Mode = [Window.MODE_WINDOWED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN][screen]
	var changes_screen := window.current_screen != target
	if window.mode == wanted and not changes_screen and (screen != Screen.WINDOW or window_size in [Vector2i.ZERO, window.size]):
		return
	# Only a window can walk to another monitor or change size.
	if window.mode != Window.MODE_WINDOWED and (changes_screen or screen == Screen.WINDOW):
		window.mode = Window.MODE_WINDOWED
	if changes_screen:
		window.current_screen = target
	if screen == Screen.WINDOW:
		if window_size != Vector2i.ZERO:
			var room := DisplayServer.screen_get_usable_rect(target)
			window.size = window_size.min(room.size)
			window.position = room.position + (room.size - window.size) / 2
	else:
		window.mode = wanted


static func _read(key: StringName) -> Variant:
	return (load("res://scripts/look/preferences.gd") as GDScript).get(key)


static func _write(key: StringName, value: Variant) -> void:
	(load("res://scripts/look/preferences.gd") as GDScript).set(key, value)
