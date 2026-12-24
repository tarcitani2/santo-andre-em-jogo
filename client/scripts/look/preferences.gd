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
## Automated runs neither read nor change what the person chose.
static var frozen := false


static func restore() -> void:
	var file := ConfigFile.new()
	if frozen or file.load(FILE) != OK:
		return
	volume = clampf(float(file.get_value(SECTION, "volume", volume)), 0.0, 1.0)
	fullscreen = bool(file.get_value(SECTION, "fullscreen", fullscreen))
	calm = bool(file.get_value(SECTION, "calm", calm))
	player_name = str(file.get_value(SECTION, "player_name", player_name))


static func save() -> void:
	if frozen:
		return
	var file := ConfigFile.new()
	file.set_value(SECTION, "volume", volume)
	file.set_value(SECTION, "fullscreen", fullscreen)
	file.set_value(SECTION, "calm", calm)
	file.set_value(SECTION, "player_name", player_name)
	file.save(FILE)


static func apply(window: Window) -> void:
	AudioServer.set_bus_volume_linear(0, volume)
	if fullscreen != (window.mode == Window.MODE_FULLSCREEN):
		window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
