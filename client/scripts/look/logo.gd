class_name Logo
extends Control
## The name of the game as it would be painted on a wall: three bars, a red slab and letters
## that cross its border.

const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")
const SIZE := Vector2(500, 190)


func _init() -> void:
	custom_minimum_size = Vector2(320, 0)
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var unit := size.y / SIZE.y
	draw_set_transform_matrix(Transform2D(-0.055, Vector2.ONE * unit, 0.0, Vector2(6, 34) * unit))
	var slab := PackedVector2Array([Vector2(34, 22), Vector2(492, 10), Vector2(470, 100), Vector2(300, 100), Vector2(294, 146), Vector2(10, 150)])
	draw_colored_polygon(Transform2D(0.0, Vector2(9, 11)) * slab, Palette.INK)
	draw_colored_polygon(slab, Palette.STRIKE)
	draw_polyline(slab + PackedVector2Array([slab[0]]), Palette.INK, 5.0, true)
	for bar: int in 3:
		var x := 318.0 + bar * 27.0
		var shape := PackedVector2Array([Vector2(x + 14, 112), Vector2(x + 30, 112), Vector2(x + 17, 150), Vector2(x + 1, 150)])
		draw_colored_polygon(shape, Palette.CLOCK)
		draw_polyline(shape + PackedVector2Array([shape[0]]), Palette.INK, 4.0, true)
	_write("SANTO ANDRÉ", Vector2(38, 88), 82, Palette.PAPER)
	_write("em jogo", Vector2(34, 142), 58, Palette.CLOCK)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _write(text: String, at: Vector2, letters: int, color: Color) -> void:
	draw_string_outline(LETTERS, at + Vector2(4, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 16, Palette.INK)
	draw_string_outline(LETTERS, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 16, Palette.INK)
	draw_string(LETTERS, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, color)
