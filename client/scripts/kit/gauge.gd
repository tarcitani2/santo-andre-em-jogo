class_name Gauge
extends HSlider
## A slider with body: leaning rail, gold up to the value and a square handle.

const RAIL := 14.0
const HANDLE := Vector2(18, 28)


func _init() -> void:
	max_value = 1.0
	step = 0.05
	custom_minimum_size.y = 32.0
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	# Everything is drawn below, so what the theme would draw goes away.
	for style: StringName in [&"slider", &"grabber_area", &"grabber_area_highlight", &"focus"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	var nothing := ImageTexture.create_from_image(Image.create_empty(int(HANDLE.x), int(HANDLE.y), false, Image.FORMAT_RGBA8))
	for icon: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		add_theme_icon_override(icon, nothing)
	for change: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		change.connect(queue_redraw)


func _draw() -> void:
	var middle := size.y / 2.0
	var rail := Rect2(2, middle - RAIL / 2.0, size.x - 4.0, RAIL)
	var at := HANDLE.x / 2.0 + (size.x - HANDLE.x) * ratio
	draw_colored_polygon(Kit.slab(rail, 5.0), Palette.SLATE)
	if ratio > 0.02:
		draw_colored_polygon(Kit.slab(Rect2(rail.position, Vector2(at, RAIL)), 5.0), Palette.CLOCK)
	Kit.edge(self, Kit.slab(rail, 5.0), Palette.INK, 2.5)
	var handle := Kit.slab(Rect2(Vector2(at, middle) - HANDLE / 2.0, HANDLE), 5.0)
	draw_colored_polygon(Kit.moved(handle, Vector2(2, 3)), Palette.INK)
	draw_colored_polygon(handle, Kit.GOLD_LIGHT if get_global_rect().has_point(get_global_mouse_position()) else Kit.CREAM)
	Kit.edge(self, handle, Palette.SIGNED if has_focus(true) else Palette.INK, 3.0)
