class_name CaseStamp
extends Control
## The verdict: red ink that falls over the board. Its position is its middle.

const WORD := "CULPADOS"
const LETTERS := 38
const ANGLE := -0.16

var _share := 1.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 1


func fall() -> void:
	show()
	Sounds.play(&"stamp")
	var tween := create_tween()
	tween.tween_method(_grow, 0.0, 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _grow(share: float) -> void:
	_share = share
	queue_redraw()


func _draw() -> void:
	var wide := Kit.wide(Kit.LETTERS, WORD, LETTERS) + 34.0
	draw_set_transform(Vector2.ZERO, ANGLE, Vector2.ONE * lerpf(2.6, 1.0, _share))
	var ink := Color(Palette.STRIKE, 0.92 * _share)
	for ring: Array in [[0.0, 5.0], [7.0, 2.0]]:
		draw_rect(Rect2(-wide / 2.0, -27, wide, 54).grow(-ring[0]), ink, false, ring[1])
	draw_string(Kit.LETTERS, Vector2(-wide / 2.0, 14), WORD, HORIZONTAL_ALIGNMENT_CENTER, wide, LETTERS, ink)
	draw_set_transform(Vector2.ZERO)
