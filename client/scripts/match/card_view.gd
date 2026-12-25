class_name CardView
extends Control
## One card: coloured head, burst with the drawing, title, rule and how to use it.
## The back is the same for every family, so it tells nothing.

const SIZE := Vector2(196, 276)
const LETTERS: Font = preload("res://fonts/trilho.ttf")
const TEXT: Font = preload("res://fonts/sinalizacao.tres")
const STRONG: Font = preload("res://fonts/sinalizacao_negrito.tres")
const FLIP_SECONDS := 0.3

var code := ""
var is_back := false:
	set(value):
		is_back = value
		queue_redraw()


static func create(of: String, back := false) -> CardView:
	var card := CardView.new()
	card.code = of
	card.is_back = back
	card.custom_minimum_size = SIZE
	card.size = SIZE
	card.pivot_offset = SIZE / 2.0
	card.mouse_filter = MOUSE_FILTER_IGNORE
	return card


## Leaves the pile, lands and turns.
func deal(from: Vector2, delay: float, reveal := true) -> void:
	if Preferences.calm:
		is_back = not reveal
		return
	var home := position
	var wide := scale.x
	position = home + from
	rotation = -0.4
	modulate.a = 0.0
	is_back = true
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(self, "modulate:a", 1.0, 0.05)
	tween.parallel().tween_property(self, "position", home, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "rotation", 0.0, 0.42)
	if reveal:
		tween.tween_property(self, "scale:x", 0.04 * wide, FLIP_SECONDS / 2.0)
		tween.tween_callback(func() -> void: is_back = false)
		tween.tween_property(self, "scale:x", wide, FLIP_SECONDS / 2.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2(6, 7), size), Palette.INK)
	if is_back:
		_draw_back()
		return
	var face := Cards.face(code)
	var color := Cards.FAMILY_COLORS[face.family]
	draw_rect(Rect2(Vector2.ZERO, size), Palette.INK)
	draw_rect(Rect2(3, 3, size.x - 6, 25), color)
	draw_string(STRONG, Vector2(11, 21), Cards.FAMILY_NAMES[face.family], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.INK)
	_draw_bars(Vector2(size.x - 40, 9), 13.0, Palette.INK)
	var picture := Rect2(3, 31, size.x - 6, 104)
	_draw_burst(picture, color)
	_draw_seal(picture.get_center(), face.icon, color)
	var body := Rect2(3, 138, size.x - 6, size.y - 141)
	draw_rect(body, Color("fffaf0"))
	var letters := 25
	while letters > 14 and LETTERS.get_string_size(face.title, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > size.x - 26:
		letters -= 1
	draw_string(LETTERS, Vector2(13, 165), face.title, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Palette.INK)
	draw_multiline_string(TEXT, Vector2(13, 186), face.rule, HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, 14, 4, Palette.INK)
	draw_dashed_line(Vector2(13, size.y - 27), Vector2(size.x - 13, size.y - 27), Palette.INK, 1.5, 5.0)
	draw_string(STRONG, Vector2(13, size.y - 11), Cards.FAMILY_USES[face.family], HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, 12, Palette.INK)


func _draw_back() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.PAPER)
	var inside := Rect2(Vector2.ONE * 7, size - Vector2.ONE * 14)
	draw_rect(inside, Palette.INK)
	var x := -inside.size.y
	while x < inside.size.x:
		var points := Geometry2D.intersect_polygons(
			PackedVector2Array([inside.position, Vector2(inside.end.x, inside.position.y), inside.end, Vector2(inside.position.x, inside.end.y)]),
			PackedVector2Array([inside.position + Vector2(x + inside.size.y * 0.5, 0), inside.position + Vector2(x + 9 + inside.size.y * 0.5, 0), Vector2(inside.position.x + x + 9, inside.end.y), Vector2(inside.position.x + x, inside.end.y)]))
		for part: PackedVector2Array in points:
			draw_colored_polygon(part, Palette.SLATE)
		x += 20.0
	var middle := size / 2.0
	draw_colored_polygon(PackedVector2Array([middle + Vector2(-84, -30), middle + Vector2(92, -48), middle + Vector2(84, 30), middle + Vector2(-92, 48)]), Palette.STRIKE)
	draw_set_transform(middle, -0.1)
	draw_string(LETTERS, Vector2(-70, 14), "ANDRÉ", HORIZONTAL_ALIGNMENT_CENTER, 140, 42, Palette.PAPER)
	draw_set_transform(Vector2.ZERO)


func _draw_burst(area: Rect2, color: Color) -> void:
	draw_rect(area, Palette.INK)
	var frame := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	var middle := area.get_center()
	for ray: int in 16:
		var angle := TAU * ray / 16.0 + 0.12
		var wedge := PackedVector2Array([middle, middle + Vector2.from_angle(angle) * 180.0, middle + Vector2.from_angle(angle + 0.2) * 180.0])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(frame, wedge):
			draw_colored_polygon(part, color)


## The drawing on a tilted slip of paper, with its own shadow.
func _draw_seal(middle: Vector2, icon: String, color: Color) -> void:
	draw_set_transform(middle, -0.12)
	draw_rect(Rect2(-34, -31, 76, 76), Palette.INK)
	draw_rect(Rect2(-41, -39, 78, 78), Palette.PAPER)
	draw_rect(Rect2(-41, -39, 78, 78), Palette.INK, false, 3.5)
	Icons.draw(self, icon, Rect2(-32, -30, 60, 60), Palette.INK, 2.7, color.lightened(0.15))
	draw_set_transform(Vector2.ZERO)


func _draw_bars(at: Vector2, height: float, color: Color) -> void:
	for bar: int in 3:
		var x := at.x + bar * 9.0
		draw_colored_polygon(PackedVector2Array([Vector2(x + 5, at.y), Vector2(x + 9.5, at.y), Vector2(x + 4.5, at.y + height), Vector2(x, at.y + height)]), color)
