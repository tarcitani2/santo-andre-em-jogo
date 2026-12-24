class_name ToolKey
extends Button
## A square key with a drawing, a word and sometimes a number that asks for attention.

const STRONG: Font = preload("res://fonts/sinalizacao_negrito.tres")

var icon_title := ""
var badge := 0:
	set(value):
		badge = value
		queue_redraw()


static func create(icon_name: String, word: String, action: Callable) -> ToolKey:
	var key := ToolKey.new()
	key.icon_title = icon_name
	key.text = word
	key.theme_type_variation = &"ToolButton"
	key.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	key.custom_minimum_size = Vector2(0, 56)
	key.size_flags_horizontal = SIZE_EXPAND_FILL
	key.pressed.connect(action)
	return key


func _ready() -> void:
	# The word sits on the floor of the key and the drawing above it.
	add_theme_stylebox_override(&"normal", _lowered(&"normal"))
	add_theme_stylebox_override(&"hover", _lowered(&"hover"))
	add_theme_stylebox_override(&"pressed", _lowered(&"pressed"))
	add_theme_stylebox_override(&"disabled", _lowered(&"disabled"))
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _lowered(state: StringName) -> StyleBox:
	var box := get_theme_stylebox(state).duplicate() as StyleBox
	box.content_margin_top = 36
	box.content_margin_bottom = 3
	return box


func _draw() -> void:
	var lit := is_hovered() and not disabled
	var color := Palette.INK if lit else (Palette.PAPER if not disabled else Palette.NEUTRAL)
	add_theme_color_override(&"font_hover_color", Palette.INK)
	Icons.draw(self, icon_title, Rect2(size.x / 2.0 - 13, 7, 26, 26), color, 2.8)
	if badge > 0:
		var at := Vector2(size.x - 13, 11)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -10), at + Vector2(13, -10), at + Vector2(9, 10), at + Vector2(-12, 10)]), Palette.STRIKE)
		draw_string(STRONG, at + Vector2(-10, 6), str(badge), HORIZONTAL_ALIGNMENT_CENTER, 20, 15, Palette.INK)
