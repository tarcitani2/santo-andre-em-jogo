class_name SquareKey
extends Button
## The yellow square with an X that closes a window.

const SIDE := 46.0


static func create(action: Callable) -> SquareKey:
	var key := SquareKey.new()
	key.theme_type_variation = &"BareButton"
	key.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	key.size = Vector2(SIDE + 8.0, SIDE + 10.0)
	key.tooltip_text = "Fechar"
	key.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	key.pressed.connect(action)
	MenuSounds.mark(key, &"back")
	for change: Signal in [key.mouse_entered, key.mouse_exited, key.focus_entered, key.focus_exited, key.button_down, key.button_up]:
		change.connect(key.queue_redraw)
	return key


func _draw() -> void:
	var down := Vector2(2, 3) if is_pressed() else Vector2.ZERO
	var face := PackedVector2Array([Vector2(5, 0), Vector2(SIDE, 3), Vector2(SIDE - 4, SIDE), Vector2(0, SIDE - 3)])
	draw_colored_polygon(Kit.moved(face, Vector2(5, 7)), Palette.INK)
	face = Kit.moved(face, down)
	draw_colored_polygon(face, Kit.CREAM if is_hovered() else Palette.CLOCK)
	Kit.edge(self, face, Palette.SIGNED if has_focus(true) else Palette.INK, 4.0)
	var middle := Vector2(SIDE, SIDE) / 2.0 + down
	for way: Vector2 in [Vector2(9, 9), Vector2(9, -9)]:
		draw_line(middle - way, middle + way, Palette.INK, 8.0, true)
