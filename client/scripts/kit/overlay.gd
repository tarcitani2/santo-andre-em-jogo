class_name Overlay
extends Control
## One task in front of everything else. The table behind keeps running: opening a window never
## buys time. Esc closes it and the focus goes back to where it was.

signal closed

var can_close := true
var _came_from: Control
## Whether that focus had an outline. A click leaves none, and coming back must not draw one.
var _was_outlined := false


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)


func _ready() -> void:
	_came_from = get_viewport().gui_get_focus_owner()
	_was_outlined = _came_from != null and _came_from.has_focus(true)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if can_close:
			MenuSounds.play(&"back")
			close()


func close() -> void:
	if is_instance_valid(_came_from) and _came_from.is_visible_in_tree():
		_came_from.grab_focus(not _was_outlined)
	closed.emit()
	queue_free()


## Lands with a small bounce, turning a little.
func land(what: Control) -> void:
	if Preferences.calm:
		return
	what.pivot_offset = what.size / 2.0
	what.scale = Vector2(0.94, 0.94)
	what.rotation = -0.02
	var tween := create_tween().set_parallel()
	tween.tween_property(what, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(what, "rotation", 0.0, 0.16)
