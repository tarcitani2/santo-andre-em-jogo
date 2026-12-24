class_name Preferences
extends RefCounted
## Choices of this computer only. They never reach the server.

const FILE := "user://preferences.cfg"
const SECTION := "local"

static var volume := 0.7
static var fullscreen := false
## Fewer camera moves and gestures, and a fixed time of day.
static var calm := false
static var player_name := ""
## Strength of what the characters shout here. See Lines.
static var language := Lines.LIGHT
static var look: Appearance
static var color := -1
## Automated runs neither read nor change what the person chose.
static var frozen := false


static func restore() -> void:
	var file := ConfigFile.new()
	if frozen or file.load(FILE) != OK:
		_invent()
		return
	volume = clampf(float(file.get_value(SECTION, "volume", volume)), 0.0, 1.0)
	fullscreen = bool(file.get_value(SECTION, "fullscreen", fullscreen))
	calm = bool(file.get_value(SECTION, "calm", calm))
	player_name = str(file.get_value(SECTION, "player_name", player_name))
	language = clampi(int(file.get_value(SECTION, "language", language)), Lines.CLEAN, Lines.RAW)
	color = int(file.get_value(SECTION, "color", color))
	var saved: Variant = file.get_value(SECTION, "look", null)
	if saved is Dictionary:
		look = Appearance.from(saved as Dictionary)
	_invent()


## Nobody starts without a face.
static func _invent() -> void:
	if look == null:
		look = Appearance.shuffled()
	if color < 0 or color >= Palette.PEOPLE.size():
		color = randi() % Palette.PEOPLE.size()


static func save() -> void:
	if frozen:
		return
	var file := ConfigFile.new()
	file.set_value(SECTION, "volume", volume)
	file.set_value(SECTION, "fullscreen", fullscreen)
	file.set_value(SECTION, "calm", calm)
	file.set_value(SECTION, "player_name", player_name)
	file.set_value(SECTION, "language", language)
	file.set_value(SECTION, "color", color)
	if look != null:
		file.set_value(SECTION, "look", look.to_dictionary())
	file.save(FILE)


static func apply(window: Window) -> void:
	AudioServer.set_bus_volume_linear(0, volume)
	if fullscreen != (window.mode == Window.MODE_FULLSCREEN):
		window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
