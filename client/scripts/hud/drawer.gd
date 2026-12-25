class_name Drawer
extends Control
## Keeps the paper of the match at the right edge. It comes in by itself when there is something
## to read or to answer and goes back when that is over. An edge always stays on the screen, so
## everybody sees that there is more there, and pulls it.
## Whoever pulls it with nothing to answer keeps it open until pushing it back.

signal moved
## The person pushed it back.
signal pushed

const SECONDS := 0.32
## Between two things to read it does not go away and come back.
const LINGER := 0.8
const WIDE := 308.0
const EDGE := 10.0
## Part of the paper that stays on the screen.
const PEEK := 46.0
const NUDGE := 10.0
const PULL := Vector2(27, 84)
const PULL_AT := -12.0
## Space between the paper and what is next to it.
const GAP := 10.0

var is_open := false

var _paper: Dossier
var _pull := Button.new()
var _cover := Control.new()
var _reason := ""
## The reason that was on the paper when the person pushed it back.
var _dismissed := ""
var _is_pinned := false
var _linger := 0.0
var _slide: Tween
var _shift := WIDE + EDGE - PEEK:
	set(value):
		_shift = value
		offset_left = -WIDE - EDGE + value
		offset_right = -EDGE + value


func _ready() -> void:
	_paper = get_node("%Sheet")
	_cover.tooltip_text = "Abrir a ficha"
	_cover.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_cover.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	_cover.offset_right = PEEK + NUDGE
	_cover.gui_input.connect(func(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			_cover.accept_event()
			toggle())
	add_child(_cover)
	_pull.theme_type_variation = &"BareButton"
	_pull.focus_mode = FOCUS_NONE
	_pull.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_pull.size = PULL
	_pull.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT, PRESET_MODE_KEEP_SIZE)
	_pull.offset_left = PULL_AT
	_pull.offset_right = PULL_AT + PULL.x
	_pull.pressed.connect(toggle)
	_pull.draw.connect(_draw_pull)
	add_child(_pull)
	for part: Control in [_cover, _pull]:
		part.mouse_entered.connect(_lean_out.bind(NUDGE))
		part.mouse_exited.connect(_lean_out.bind(0.0))
	_shift = _shift
	_settle()


## What asks for the paper now, or nothing.
func want(reason: String) -> void:
	if reason == _reason:
		return
	if reason.is_empty():
		_dismissed = ""
	_reason = reason
	_pull.queue_redraw()


func toggle() -> void:
	if is_open:
		_is_pinned = false
		_dismissed = _reason
		_linger = 0.0
		pushed.emit()
	elif _reason.is_empty():
		_is_pinned = true
	else:
		_dismissed = ""
	Sounds.play(&"card", 1.25, 0.45)


## Width of the screen that it takes now, with the space next to it.
func room() -> float:
	return (WIDE if is_open else PEEK - EDGE) + EDGE + GAP


func _process(delta: float) -> void:
	var is_needed := _has_news()
	_linger = LINGER if is_needed else _linger - delta
	var lingers := is_open and _reason.is_empty() and _linger > 0.0
	_open(_is_pinned or is_needed or lingers)


func _has_news() -> bool:
	return not _reason.is_empty() and _reason != _dismissed


func _open(yes: bool) -> void:
	if yes == is_open:
		return
	is_open = yes
	_paper.hush()
	_settle()
	_go_to(0.0 if is_open else WIDE + EDGE - PEEK)
	moved.emit()


## What is off the screen does not take the mouse nor the keyboard.
func _settle() -> void:
	_cover.visible = not is_open
	_pull.tooltip_text = "Recolher a ficha" if is_open else "Abrir a ficha"
	_paper.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED if is_open else FOCUS_BEHAVIOR_DISABLED
	_pull.queue_redraw()


func _lean_out(distance: float) -> void:
	_pull.queue_redraw()
	if not is_open:
		_go_to(WIDE + EDGE - PEEK - distance)


func _go_to(shift: float) -> void:
	if _slide != null:
		_slide.kill()
	if Preferences.calm:
		_shift = shift
		return
	_slide = create_tween()
	_slide.tween_property(self, "_shift", shift, SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Red when it went back with something still waiting for an answer.
func _draw_pull() -> void:
	var is_waiting := not is_open and not _reason.is_empty()
	var ground := Palette.STRIKE if is_waiting else (Kit.GOLD_LIGHT if _pull.is_hovered() else Palette.CLOCK)
	var slab := PackedVector2Array([Vector2(6, 0), Vector2(PULL.x - 3.0, 0), Vector2(PULL.x - 3.0, PULL.y - 4.0), Vector2(6, PULL.y - 4.0), Vector2(0, PULL.y - 14.0), Vector2(0, 10)])
	Kit.plate(_pull, slab, ground, 2.5, Vector2(2, 3))
	Icons.draw(_pull, "right" if is_open else "left", Rect2(3, PULL.y / 2.0 - 11.0, 18, 18), Kit.CREAM if is_waiting else Palette.INK, 5.0)
