class_name Paper
extends MarginContainer
## A sheet of the papers of the game: ink edge, hard shadow, a torn foot and a coloured tab.
## Whatever is written goes inside with the small helpers below, from top to bottom.

const TAB := 34.0
const FOOT := 9.0
## New keys that take the place of others do not listen during this time.
const QUIET_MS := 350
const LETTERS: Font = preload("res://fonts/sinalizacao_negrito.tres")

var tab_text := "":
	set(value):
		tab_text = value
		queue_redraw()
var tab_note := "":
	set(value):
		tab_note = value
		queue_redraw()
var tab_color := Palette.CLOCK:
	set(value):
		tab_color = value
		queue_redraw()
var shadow := Palette.SLATE
## Above zero, the sheet is only as tall as what is written on it, up to this.
var tallest := 0.0

var _body: VBoxContainer
var _scroll: ScrollContainer
var _subject := ""
var _quiet_until_ms := 0


func _init() -> void:
	add_theme_constant_override("margin_left", 18)
	add_theme_constant_override("margin_right", 14)
	add_theme_constant_override("margin_top", int(TAB) + 12)
	add_theme_constant_override("margin_bottom", int(FOOT) + 10)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 7)
	_scroll.add_child(_body)


func _draw() -> void:
	var sheet := PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0)])
	# Perforated foot, like a receipt.
	var teeth := maxi(8, int(size.x / 13.0))
	for tooth: int in range(teeth, -1, -1):
		sheet.append(Vector2(size.x * tooth / teeth, size.y - (FOOT if tooth % 2 == 0 else 0.0)))
	draw_colored_polygon(Transform2D(0.0, Vector2(6, 7)) * sheet, shadow)
	draw_colored_polygon(sheet, Palette.PAPER)
	draw_rect(Rect2(0, 0, size.x, TAB), tab_color)
	draw_rect(Rect2(0, TAB, size.x, 3), Palette.INK)
	draw_polyline(sheet + PackedVector2Array([sheet[0]]), Palette.INK, 3.0, true)
	draw_string(LETTERS, Vector2(18, 24), tab_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 110, 17, _on_tab())
	draw_string(LETTERS, Vector2(size.x - 176, 24), tab_note, HORIZONTAL_ALIGNMENT_RIGHT, 160, 17, _on_tab())


func _on_tab() -> Color:
	return Palette.PAPER if tab_color in [Palette.DEBT, Palette.INK, Palette.SLATE] else Palette.INK


func _process(_delta: float) -> void:
	if tallest <= 0.0 or not is_visible_in_tree():
		return
	var tall := minf(_body.get_combined_minimum_size().y + TAB + FOOT + 34.0, tallest)
	if not is_equal_approx(size.y, tall):
		custom_minimum_size.y = tall
		size.y = tall


## A clean sheet about something. The same subject may be written again without a pause.
func start(subject: String) -> void:
	clear()
	if subject != _subject:
		_subject = subject
		_quiet_until_ms = Time.get_ticks_msec() + QUIET_MS


func is_quiet() -> bool:
	return Time.get_ticks_msec() < _quiet_until_ms


func clear() -> void:
	for child: Node in _body.get_children():
		_body.remove_child(child)
		child.queue_free()


func put(node: Control) -> Control:
	_body.add_child(node)
	return node


func write(text: String, style: StringName = &"Label") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = style
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(label)
	return label


## A name on the left and an exact value on the right, on a dotted line.
func row(left: String, right: String, strong := false) -> void:
	var line := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = left
	name_label.theme_type_variation = &"Label" if not strong else &"Strong"
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	name_label.clip_text = true
	var value := Label.new()
	value.text = right
	value.theme_type_variation = &"Strong"
	line.add_child(name_label)
	line.add_child(value)
	_body.add_child(line)


func dash() -> void:
	_body.add_child(Dash.new())


func button(text: String, action: Callable, style: StringName = &"LineButton", enabled := true) -> Button:
	var key := Button.new()
	key.text = text
	key.theme_type_variation = style
	key.disabled = not enabled
	key.pressed.connect(func() -> void:
		if not is_quiet():
			action.call())
	_body.add_child(key)
	return key


class Dash:
	extends Control

	func _init() -> void:
		custom_minimum_size = Vector2(0, 7)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_dashed_line(Vector2(0, 3), Vector2(size.x, 3), Color(Palette.INK, 0.45), 2.0, 7.0)
