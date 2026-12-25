class_name MenuSounds
extends RefCounted
## The voice of buttons and menus. Every button that enters the tree answers by itself; one that
## means something special says so with `mark`.
##
## The files come from tools/music. Somebody may put others in sounds/local/, which is neither
## in git nor in the exported game, and choose them in the settings of that computer.

const FOLDER := "res://sounds/menu/%s.wav"
const OWN_FOLDER := "res://sounds/local/%s.wav"
const META := &"menu_sound"
const SILENT := &""
const GAIN := 1.5
## Each role and the volume of the file that this person brought for it.
const ROLES: Dictionary[StringName, float] = {
	&"cursor": 0.7, &"select": 0.6, &"choose": 1.0, &"confirm": 0.55, &"back": 1.1, &"denied": 0.9,
	&"open": 0.85, &"character": 1.3, &"ready": 1.0, &"all_ready": 0.9, &"room": 0.45, &"start": 0.45,
}
const STEPS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"]
## Sweeping the mouse over a row must not become a rattle.
const CURSOR_EVERY_MS := 45

static var _streams: Dictionary[String, AudioStream] = {}
static var _last_cursor_ms := 0


static func play(role: StringName) -> void:
	if role == SILENT:
		return
	if role == &"cursor":
		if Time.get_ticks_msec() - _last_cursor_ms < CURSOR_EVERY_MS:
			return
		_last_cursor_ms = Time.get_ticks_msec()
	Sounds.play_stream(prepare(role), 1.0, ROLES[role] if _is_own(role) else GAIN, Preferences.MENU_BUS)


## Loads the sound, if possible before somebody needs it.
static func prepare(role: StringName) -> AudioStream:
	var path := (OWN_FOLDER if _is_own(role) else FOLDER) % role
	if not _streams.has(path):
		_streams[path] = load(path)
	return _streams[path]


## Whether this computer has sounds of its own.
static func has_own() -> bool:
	return ResourceLoader.exists(OWN_FOLDER % &"select")


static func _is_own(role: StringName) -> bool:
	return Preferences.own_sounds and ResourceLoader.exists(OWN_FOLDER % role)


## What this button plays when pressed, instead of what its style suggests.
static func mark(button: BaseButton, role: StringName) -> void:
	button.set_meta(META, role)


## Called for everything that enters the tree.
static func listen(node: Node) -> void:
	if node is BaseButton:
		var button := node as BaseButton
		if button.pressed.is_connected(_on_pressed.bind(button)):
			return
		button.pressed.connect(_on_pressed.bind(button))
		button.mouse_entered.connect(_on_pointed.bind(button))
		button.focus_entered.connect(_on_focused.bind(button))
		button.gui_input.connect(_on_input.bind(button))
	elif node is PopupMenu:
		var list := node as PopupMenu
		if not list.id_focused.is_connected(_on_listed):
			list.id_focused.connect(_on_listed)
			list.id_pressed.connect(_on_picked)


static func _on_pressed(button: BaseButton) -> void:
	var usual := &"open" if button is ToolKey else &"select"
	play(button.get_meta(META, usual))


static func _on_pointed(button: BaseButton) -> void:
	if not button.disabled and button.get_meta(META, &"cursor") != SILENT:
		play(&"cursor")


## Only when the keyboard walks. A click or a screen that opens also moves the focus.
static func _on_focused(_button: BaseButton) -> void:
	if STEPS.any(func(step: StringName) -> bool: return Input.is_action_pressed(step)):
		play(&"cursor")


## A button that is off says so.
static func _on_input(event: InputEvent, button: BaseButton) -> void:
	var click := event as InputEventMouseButton
	if button.disabled and click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		play(&"denied")


static func _on_listed(_id: int) -> void:
	play(&"cursor")


static func _on_picked(_id: int) -> void:
	play(&"choose")
