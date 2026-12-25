class_name TurnPlate
extends Control
## Whose turn it is and what that person has to do now: a face on a frame, the name on a red slab
## and the task on a gold strip under it.

const FACE := Rect2(4, 0, 102, 94)
const LEAN := 13.0
const LETTERS := 29
const TASK_LETTERS := 18
const TASKS: Dictionary[String, String] = {
	"awaiting_roll": "Lançar dados", "awaiting_purchase": "Comprar ou passar", "awaiting_payment": "Pagar a dívida",
	"awaiting_end_turn": "Fechar o turno", "awaiting_discard": "Descartar carta",
}

## How far to the left it still is while it slides in.
var _push := 0.0:
	set(value):
		_push = value
		_face.position.x = FACE.position.x + 8.0 + value
		queue_redraw()
var _name := ""
var _task := ""
var _slide: Tween
var _face := Portrait.create(-1, Vector2.ZERO)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_face.position = FACE.position + Vector2(8, 7)
	_face.size = FACE.size - Vector2(16, 14)
	_face.slant = LEAN * _face.size.y / FACE.size.y
	add_child(_face)


func refresh(data: MatchData) -> void:
	var turn := data.turn()
	var next := "Sua vez" if turn == data.me else "Vez de %s" % data.player_name(turn)
	var is_new := _name != next and not _name.is_empty()
	_name = next
	_task = _describe(data)
	_face.character = data.character(turn)
	queue_redraw()
	if is_new and not Preferences.calm:
		if _slide != null:
			_slide.kill()
		_slide = create_tween()
		_slide.tween_property(self, "_push", 0.0, 0.35).from(-size.x * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _describe(data: MatchData) -> String:
	if data.view.get("attack") != null:
		return "Sabotagem no ar"
	if data.has_open_window():
		return "Disputa aberta"
	if data.phase_kind() == "awaiting_roll" and data.is_jailed(data.turn()):
		return "Sair da prisão"
	return TASKS.get(data.phase_kind(), "")


func _draw() -> void:
	if _name.is_empty():
		return
	draw_set_transform(Vector2(_push, 0))
	var title := _name.to_upper()
	var left := FACE.end.x - 16.0
	var room := size.x - left - 48.0
	var letters := Kit.fit(Kit.UPRIGHT, title, LETTERS, room)
	var wide := Kit.wide(Kit.UPRIGHT, title, letters) + 58.0
	var slab := PackedVector2Array([Vector2(left, 5), Vector2(left + wide + 8, 5), Vector2(left + wide - 6, 55), Vector2(left, 55)])
	Kit.plate(self, slab, Palette.CLOCK)
	draw_colored_polygon(Kit.inside(slab, 5.0), Palette.STRIKE)
	Kit.edge(self, Kit.inside(slab, 5.0), Palette.INK, 2.0)
	var base := Vector2(left + 26, 30 + letters * 0.36)
	draw_string_outline(Kit.UPRIGHT, base + Vector2(1.5, 2), title, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 8, Palette.INK)
	draw_string(Kit.UPRIGHT, base, title, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Kit.CREAM)
	if not _task.is_empty():
		var task := _task.to_upper()
		var strip_wide := Kit.wide(Kit.UPRIGHT, task, TASK_LETTERS) + 62.0
		Kit.plate(self, PackedVector2Array([Vector2(left, 57), Vector2(left + strip_wide + 7, 57), Vector2(left + strip_wide, 84), Vector2(left, 84)]), Palette.CLOCK, 2.5, Vector2(4, 5))
		draw_colored_polygon(PackedVector2Array([Vector2(left + 24, 63), Vector2(left + 36, 70.5), Vector2(left + 24, 78)]), Palette.INK)
		draw_string(Kit.UPRIGHT, Vector2(left + 44, 77), task, HORIZONTAL_ALIGNMENT_LEFT, -1, TASK_LETTERS, Palette.INK)
	Kit.plate(self, Kit.slab(FACE, LEAN), Kit.CREAM)
