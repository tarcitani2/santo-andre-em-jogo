class_name Modal
extends Control
## One task in front of everything else. The table behind keeps running: opening a dialog
## never buys time. Esc closes it and the focus goes back to where it was.

signal closed

var paper: Paper

var _came_from: Control
## The sheet is only as tall as what is written on it, up to this.
var _tallest := 0.0


static func open(on: Node, title: String, width: float, height: float, color := Palette.CLOCK) -> Modal:
	var modal := Modal.new()
	modal._build(title, Vector2(width, height), color)
	on.add_child(modal)
	return modal


func _build(title: String, wanted: Vector2, color: Color) -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(Palette.INK, 0.72)
	shade.set_anchors_preset(PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	paper = Paper.new()
	_tallest = wanted.y
	paper.custom_minimum_size = Vector2(wanted.x, 0)
	paper.tab_text = title
	paper.tab_color = color
	paper.shadow = Palette.STRIKE if color != Palette.STRIKE else Palette.INK
	center.add_child(paper)
	var close_key := Button.new()
	close_key.text = "Fechar"
	close_key.theme_type_variation = &"LineButton"
	close_key.pressed.connect(close)
	paper.add_child(close_key)
	close_key.size_flags_horizontal = SIZE_SHRINK_END
	close_key.size_flags_vertical = SIZE_SHRINK_BEGIN
	# Over the tab, outside the area where the text goes.
	close_key.add_theme_constant_override(&"outline_size", 0)
	paper.sort_children.connect(func() -> void: close_key.position = Vector2(paper.size.x - close_key.size.x - 6.0, 2.0))
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Palette.PAPER if state == &"normal" else Palette.CLOCK
		box.set_border_width_all(2)
		box.border_color = Palette.INK
		box.content_margin_left = 12
		box.content_margin_right = 12
		box.content_margin_top = 2
		box.content_margin_bottom = 3
		close_key.add_theme_stylebox_override(state, box)


func _ready() -> void:
	_came_from = get_viewport().gui_get_focus_owner()
	if not Preferences.calm:
		paper.pivot_offset = Vector2(paper.custom_minimum_size.x, _tallest) / 2.0
		paper.scale = Vector2(0.94, 0.94)
		paper.rotation = -0.02
		var tween := create_tween().set_parallel()
		tween.tween_property(paper, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(paper, "rotation", 0.0, 0.16)


func _process(_delta: float) -> void:
	var tall := minf(paper.full_height(), _tallest)
	if not is_equal_approx(paper.custom_minimum_size.y, tall):
		paper.custom_minimum_size.y = tall


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if is_instance_valid(_came_from) and _came_from.is_visible_in_tree():
		_came_from.grab_focus()
	closed.emit()
	queue_free()


## Two sheets side by side inside the same paper.
func columns(gap := 22) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", gap)
	line.size_flags_vertical = SIZE_EXPAND_FILL
	paper.put(line)
	return line


## Keys in one line at the foot of a dialog.
func keys(items: Array) -> Array[Button]:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	var made: Array[Button] = []
	for item: Array in items:
		var key := Button.new()
		key.text = item[0]
		key.theme_type_variation = item[2] if item.size() > 2 else &"LineButton"
		key.size_flags_horizontal = SIZE_EXPAND_FILL
		key.pressed.connect(item[1] as Callable)
		line.add_child(key)
		made.append(key)
	paper.put(line)
	return made
