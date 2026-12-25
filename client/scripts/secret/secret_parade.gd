class_name SecretParade
extends SecretAct
## Each of the nine for two beats: the picture behind changes with a slash, a fist comes out of
## the screen with a key and the name falls over it. Then all of them at once, faster and
## faster, until everything goes dark.

const FROM := 12.0
const EACH := 2.0
const GRID := 30.0
const EACH_CELL := 0.25
const ROLL := 32.25
const DARK := 33.5
## Where each one goes in the square, so that the last one falls in the middle.
const CELLS: Array[int] = [0, 1, 2, 5, 8, 7, 6, 3, 4]
const PETALS: Array[float] = [8.0, 10.0, 6.0, 12.0, 8.0, 10.0, 14.0, 6.0, 12.0]

var _behind := ColorRect.new()
var _ground := ColorRect.new()
var _front := Control.new()


func _init() -> void:
	super()
	for sheet: ColorRect in [_behind, _ground]:
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/kaleidoscope.gdshader")
		sheet.material = paint
		sheet.set_anchors_preset(PRESET_FULL_RECT)
		sheet.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(sheet)
	_front.mouse_filter = MOUSE_FILTER_IGNORE
	_front.set_anchors_preset(PRESET_FULL_RECT)
	_front.draw.connect(_draw_front)
	add_child(_front)


## Which of the nine is on stage now.
func _who() -> int:
	return clampi(int((beat - FROM) / EACH), 0, NINE - 1)


func _move() -> void:
	var index := _who()
	var here := beat - FROM - index * EACH
	var in_grid := beat >= GRID
	_front.queue_redraw()
	for sheet: ColorRect in [_behind, _ground]:
		sheet.visible = not in_grid
	if in_grid:
		return
	_dress(_behind, maxi(index - 1, 0), 1.0, index)
	_dress(_ground, index, 1.0 if index == 0 else 1.0 - pow(1.0 - clampf(here / 0.34, 0.0, 1.0), 3.0), index)


func _dress(sheet: ColorRect, index: int, wipe: float, turn: int) -> void:
	var paint := sheet.material as ShaderMaterial
	var character := Cast.open_count() + index
	paint.set_shader_parameter(&"art", Cast.face(character, Cast.CALM, true))
	paint.set_shader_parameter(&"tint", Cast.color(character))
	paint.set_shader_parameter(&"area", size)
	paint.set_shader_parameter(&"petals", PETALS[index])
	paint.set_shader_parameter(&"time", beat * 0.7 + index * 3.0)
	paint.set_shader_parameter(&"zoom", 1.15 + 0.25 * sin(beat * 0.8) - 0.12 * exp(-fposmod(beat, 1.0) * 5.0))
	paint.set_shader_parameter(&"wipe", wipe)
	paint.set_shader_parameter(&"side", 1.0 if turn % 2 == 0 else -1.0)


func _draw_front() -> void:
	if beat < FROM or beat >= DARK + 0.5:
		return
	if beat >= DARK:
		_front.draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	elif beat >= GRID:
		_draw_grid()
	else:
		_draw_person()


func _draw_person() -> void:
	var index := _who()
	var here := beat - FROM - index * EACH
	var age := here * BEAT
	var way := 1.0 if index % 2 == 0 else -1.0
	var character := Cast.open_count() + index
	var shake := tremble(age, 20.0 * unit()) + tremble(age - BEAT, 11.0 * unit())
	_draw_slash(here, way)
	_draw_score(index, here)
	# The fist goes from far to near and does not stop at once.
	var picture := Cast.key_picture(character)
	var side := picture.get_size() * minf(size.y * 0.97 / picture.get_height(), size.x * 0.8 / picture.get_width())
	var foot := Vector2(size.x * (0.5 - 0.09 * way), size.y * 1.02) + shake
	var near := 0.35 + 0.65 * land(clampf(here / 0.42, 0.0, 1.0)) + 0.035 * here
	for ghost: int in [2, 1]:
		var fade := exp(-age * 9.0) * 0.45 / ghost
		if fade > 0.02 and not Preferences.calm:
			_put(picture, foot, side * near * (1.0 + 0.24 * ghost * (1.0 + here)), way, Color(Cast.color(character).lightened(0.4), fade))
	_put(picture, foot, side * near, way, Color.WHITE)
	_draw_name(character, here, way, shake)
	_draw_line_of(character, here, way)


## Whoever comes from the right is turned around, so the key always points inwards.
func _put(picture: Texture2D, foot: Vector2, side: Vector2, way: float, tint: Color) -> void:
	_front.draw_set_transform(foot, 0.0, Vector2(way, 1.0))
	_front.draw_texture_rect(picture, Rect2(-side.x / 2.0, -side.y, side.x, side.y), false, tint)
	_front.draw_set_transform(Vector2.ZERO)


## Ink, gold and cream run along the line that brings the new picture.
func _draw_slash(here: float, way: float) -> void:
	var part := 1.0 - pow(1.0 - clampf(here / 0.34, 0.0, 1.0), 3.0)
	if part >= 1.0:
		return
	var line := part * 1.5 - 0.25
	for band: Array in [[0.0, 46.0, Palette.INK], [46.0, 26.0, Palette.CLOCK], [72.0, 14.0, Kit.CREAM]]:
		var shape := PackedVector2Array()
		for end: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			var across := (line - (end.y - 0.5) * 0.24) * size.x + (float(band[0]) + float(band[1]) * end.x) * unit()
			shape.append(Vector2(across if way > 0.0 else size.x - across, end.y * size.y))
		_front.draw_colored_polygon(shape, band[2])


func _draw_name(character: int, here: float, way: float, shake: Vector2) -> void:
	var comes := 1.0 - pow(1.0 - clampf((here - 0.08) / 0.3, 0.0, 1.0), 3.0)
	var title := Cast.title(character).to_upper()
	# On the other side of the key, which is what everybody has to see.
	var letters := Kit.fit(Kit.LETTERS, title, int(138 * unit()), size.x * 0.52)
	var wide := Kit.wide(Kit.LETTERS, title, letters)
	var middle := Vector2(size.x * (0.5 + 0.175 * way) + (1.0 - comes) * size.x * 1.1 * way, size.y * 0.765) + shake * 1.4
	var lean := -0.052 * way
	var slab := Kit.slab(Rect2(-wide / 2.0 - 58.0 * unit(), -letters * 0.6, wide + 116.0 * unit(), letters * 1.2), 34.0 * unit())
	_front.draw_set_transform(middle, lean)
	_front.draw_colored_polygon(Kit.moved(slab, Vector2(-26.0 * way, 9.0) * unit()), Kit.CREAM)
	Kit.plate(_front, slab, Palette.STRIKE if character != Cast.count() - 1 else Palette.INK, 8.0 * unit(), Vector2(12, 14) * unit())
	_front.draw_set_transform(Vector2.ZERO)
	shout(_front, title, middle, letters, lean, 1.0, Kit.CREAM if here < 1.0 else Palette.CLOCK, Palette.INK, 0.045)
	# On the second beat, what everybody calls that one.
	var falls := clampf((here - 1.0) / 0.22, 0.0, 1.0)
	if falls <= 0.0:
		return
	var tag := Cast.tag(character).to_upper()
	var small := int(48 * unit())
	var room := Kit.wide(Kit.LETTERS, tag, small) + 60.0 * unit()
	var below := middle + Vector2(40.0 * way * unit(), letters * 0.6 + 34.0 * unit())
	_front.draw_set_transform(below, lean, Vector2.ONE * (1.0 + 0.9 * (1.0 - falls)))
	Kit.plate(_front, Kit.slab(Rect2(-room / 2.0, -small * 0.62, room, small * 1.24), 16.0 * unit()), Kit.CREAM, 6.0 * unit(), Vector2(7, 8) * unit())
	_front.draw_string(Kit.LETTERS, Vector2(-room / 2.0, small * 0.36), tag, HORIZONTAL_ALIGNMENT_CENTER, room, small, Palette.INK)
	_front.draw_set_transform(Vector2.ZERO)


## What that one says, beside the face and away from the fist.
func _draw_line_of(character: int, here: float, way: float) -> void:
	var out := land(clampf((here - 0.5) / 0.3, 0.0, 1.0)) if here > 0.5 else 0.0
	if out <= 0.0:
		return
	var letters := int(40 * unit())
	var lines := _in_two(Cast.says(character).to_upper())
	var wide := 0.0
	for line: String in lines:
		wide = maxf(wide, Kit.wide(Kit.LETTERS, line, letters))
	var half := Vector2(wide / 2.0 + 40.0 * unit(), (26.0 + 23.0 * lines.size()) * unit())
	var from_edge := maxf(half.x + 72.0 * unit(), size.x * 0.165)
	var at := Vector2(size.x - from_edge if way > 0.0 else from_edge, size.y * 0.19)
	var shape := PackedVector2Array()
	for step: int in 40:
		var angle := Vector2.from_angle(TAU * step / 40.0)
		shape.append(Vector2(signf(angle.x) * pow(absf(angle.x), 0.7), signf(angle.y) * pow(absf(angle.y), 0.7)) * half)
		if step == (16 if way > 0.0 else 3):
			shape.append(Vector2(-way * (half.x + 34.0 * unit()), half.y + 34.0 * unit()))
	_front.draw_set_transform(at, 0.04 * way, Vector2.ONE * out)
	Kit.plate(_front, shape, Kit.CREAM, 6.0 * unit(), Vector2(7, 9) * unit())
	for index: int in lines.size():
		_front.draw_string(Kit.LETTERS, Vector2(-half.x, (index - (lines.size() - 1) / 2.0) * letters * 1.04 + letters * 0.36), lines[index], HORIZONTAL_ALIGNMENT_CENTER, half.x * 2.0, letters, Palette.INK)
	_front.draw_set_transform(Vector2.ZERO)


## Breaks a line near its middle, when it is long.
func _in_two(text: String) -> PackedStringArray:
	if text.length() < 12:
		return PackedStringArray([text])
	var best := -1
	for index: int in text.length():
		if text[index] == " " and (best < 0 or absi(index * 2 - text.length()) < absi(best * 2 - text.length())):
			best = index
	return PackedStringArray([text]) if best < 0 else PackedStringArray([text.left(best), text.substr(best + 1)])


## Nine keyholes that fill up, along the edge and behind whoever is on stage.
func _draw_score(index: int, here: float) -> void:
	var gap := 46.0 * unit()
	for hole: int in NINE:
		var at := Vector2(34.0 * unit(), size.y / 2.0 + (hole - (NINE - 1) / 2.0) * gap)
		var grow := 1.0 + (1.2 * exp(-here * 6.0) if hole == index else 0.0)
		_front.draw_circle(at, 19.0 * unit() * grow, Palette.INK, true, -1.0, true)
		_front.draw_circle(at, 14.5 * unit() * grow, Palette.CLOCK if hole <= index else Palette.SLATE, true, -1.0, true)
		_front.draw_circle(at - Vector2(0, 3.0 * unit()), 4.0 * unit() * grow, Palette.INK, true, -1.0, true)
		_front.draw_colored_polygon(Transform2D(0.0, Vector2.ONE * unit() * grow, 0.0, at) * PackedVector2Array([Vector2(-1.8, -2), Vector2(1.8, -2), Vector2(4, 8), Vector2(-4, 8)]), Palette.INK)


## Everybody at once, one more for each quarter of a beat, and then into the eyes of the last.
func _draw_grid() -> void:
	_front.draw_rect(Rect2(Vector2.ZERO, size), Palette.INK)
	var dive := pow(share(ROLL, DARK), 2.4)
	var shake := Vector2.ZERO if Preferences.calm else Vector2(sin(beat * 47.0), cos(beat * 39.0)) * (3.0 + 15.0 * share(ROLL, DARK)) * unit()
	var view := Transform2D(0.3 * dive, Vector2.ONE * (1.0 + 4.6 * dive), 0.0, size / 2.0 + shake) * Transform2D(0.0, -size / 2.0)
	var gap := 9.0 * unit()
	var side := (size - Vector2(gap, gap) * 4.0) / 3.0
	for index: int in NINE:
		var age := (beat - GRID - index * EACH_CELL) * BEAT
		if age < 0.0:
			break
		var character := Cast.open_count() + index
		var cell := CELLS[index]
		var area := Rect2(Vector2(gap, gap) + Vector2(cell % 3, cell / 3) * (side + Vector2(gap, gap)), side)
		var grow := 1.0 + 0.55 * exp(-age * 15.0)
		var place := view * Transform2D(0.0, Vector2.ONE * grow, 0.0, area.get_center())
		_front.draw_set_transform_matrix(place)
		var box := Kit.box(Rect2(-side / 2.0, side))
		_front.draw_colored_polygon(box, Cast.color(character))
		Kit.halftone(_front, box, Kit.CREAM, PackedFloat32Array([0.0, 0.5, 0.75, 0.1]), 9.0 * unit())
		# On the roll they lose their temper.
		var is_mad := beat >= ROLL and int((beat - ROLL) * 6.0 + index) % 2 == 0
		var picture := Cast.face(character, &"rage" if is_mad else &"shock", true)
		var share_ := side.y * 0.97 / picture.get_height()
		var shown := picture.get_size() * share_
		_front.draw_texture_rect(picture, Rect2(-shown.x / 2.0, side.y / 2.0 - shown.y, shown.x, shown.y), false)
		Kit.edge(_front, box, Palette.INK, 7.0 * unit())
	_front.draw_set_transform_matrix(Transform2D.IDENTITY)
