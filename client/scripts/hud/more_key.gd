class_name MoreKey
extends Button
## Compact corner button for match utilities (history, settings, leave). Kept small and tucked
## beside the wallet so it does not compete with gameplay tools.

const SIDE := 36.0


func _init() -> void:
	theme_type_variation = &"BareButton"
	add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	custom_minimum_size = Vector2(SIDE, SIDE)
	tooltip_text = "Mais (Esc)"
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for change: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		change.connect(queue_redraw)


func _draw() -> void:
	var down := Vector2(2, 2) if is_pressed() and is_hovered() else Vector2.ZERO
	var plate := Kit.slab(Rect2(0, 0, size.x - 3.0, size.y - 3.0), 4.0)
	draw_colored_polygon(Kit.moved(plate, Vector2(3, 4)), Color(Palette.INK, 0.72))
	plate = Kit.moved(plate, down)
	var ground := Kit.GOLD_LIGHT if is_hovered() else Color(Kit.CREAM, 0.9)
	draw_colored_polygon(plate, ground)
	Kit.edge(self, plate, Palette.SIGNED if has_focus(true) else Palette.INK, 2.5)
	var icon_box := Rect2(Vector2(7.0, 7.0) + down, Vector2(size.x - 17.0, size.y - 17.0))
	Icons.draw_solid(self, "gear", icon_box, Palette.INK, ground)
