class_name SecretShatter
extends SecretAct
## Three blows break the menu like a window and the pieces are swallowed by a hole.

const BLOWS: Array[float] = [0.0, 2.0, 3.0]
const WORDS: Array[String] = ["CRÁS!", "TRÁS!", "BUM!"]
const PLACES: Array[Vector2] = [Vector2(0.3, 0.3), Vector2(0.72, 0.34), Vector2(0.5, 0.62)]
const LEANS: Array[float] = [-0.16, 0.13, -0.05]
const SPOKES := 17
const RINGS: Array[float] = [0.0, 0.1, 0.24, 0.42, 0.66, 1.25]
const SWALLOW := 4.0
const GONE := 7.5
const BLUE := Color("2149b8")


class Shard:
	var points: PackedVector2Array
	var places: PackedVector2Array
	var middle: Vector2
	var spin: float
	var late: float


## The screen as it was when the code was typed.
var picture: Texture2D

var _shards: Array[Shard] = []
var _hole := ColorRect.new()
var _glass := Control.new()
var _words := Control.new()
var _hole_paint := ShaderMaterial.new()
var _glass_paint := ShaderMaterial.new()
var _broken_at := Vector2.ZERO


func _init() -> void:
	super()
	_hole_paint.shader = preload("res://shaders/vortex.gdshader")
	_glass_paint.shader = preload("res://shaders/duotone.gdshader")
	_hole.material = _hole_paint
	_glass.material = _glass_paint
	for part: Control in [_hole, _glass, _words]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
		part.set_anchors_preset(PRESET_FULL_RECT)
		add_child(part)
	_glass.draw.connect(_draw_glass)
	_words.draw.connect(_draw_words)


## The same stone always breaks the window the same way.
func _break() -> void:
	_broken_at = size
	_shards.clear()
	var chance := RandomNumberGenerator.new()
	chance.seed = 1553
	var middle := size / 2.0
	var reach := size.length() / 2.0
	var corners: Array[PackedVector2Array] = []
	for ring: int in RINGS.size():
		var line := PackedVector2Array()
		for spoke: int in SPOKES:
			var angle := TAU * (spoke + chance.randf_range(-0.32, 0.32)) / SPOKES
			line.append(middle + Vector2.from_angle(angle) * reach * RINGS[ring] * chance.randf_range(0.8, 1.2))
		corners.append(line)
	for ring: int in RINGS.size() - 1:
		for spoke: int in SPOKES:
			var next := (spoke + 1) % SPOKES
			var near: Array[Vector2] = [corners[ring][spoke], corners[ring][next]]
			var far: Array[Vector2] = [corners[ring + 1][spoke], corners[ring + 1][next]]
			if ring == 0:
				_add(PackedVector2Array([middle, far[0], far[1]]), chance)
			elif chance.randf() < 0.5:
				_add(PackedVector2Array([near[0], far[0], far[1]]), chance)
				_add(PackedVector2Array([near[0], far[1], near[1]]), chance)
			else:
				_add(PackedVector2Array([near[0], far[0], near[1]]), chance)
				_add(PackedVector2Array([near[1], far[0], far[1]]), chance)


func _add(shape: PackedVector2Array, chance: RandomNumberGenerator) -> void:
	for part: PackedVector2Array in Geometry2D.intersect_polygons(shape, Kit.box(Rect2(Vector2.ZERO, size))):
		if part.size() < 3 or Geometry2D.triangulate_polygon(part).is_empty():
			continue
		var shard := Shard.new()
		for point: Vector2 in part:
			shard.middle += point / part.size()
		for point: Vector2 in part:
			shard.points.append(point - shard.middle)
			shard.places.append(point / size)
		shard.spin = chance.randf_range(-1.0, 1.0)
		shard.late = shard.middle.distance_to(size / 2.0) / size.length() * 1.5 + chance.randf_range(0.0, 0.25)
		_shards.append(shard)


func _move() -> void:
	if size.y > 1.0 and _broken_at != size:
		_break()
	var blow := 0.0
	for when: float in BLOWS:
		if beat >= when:
			blow = when
	var shake := tremble(since(blow), 30.0 * unit())
	if beat > SWALLOW:
		shake = Vector2(sin(since(SWALLOW) * 83.0), cos(since(SWALLOW) * 71.0)) * 9.0 * share(SWALLOW, GONE) * unit() * (0.0 if Preferences.calm else 1.0)
	_glass.position = shake
	var strong := 0.0 if beat < BLOWS[1] else 1.0
	_glass_paint.set_shader_parameter(&"amount", strong)
	_glass_paint.set_shader_parameter(&"middle", Palette.STRIKE if beat < BLOWS[2] else BLUE)
	_glass_paint.set_shader_parameter(&"pitch", 7.0 * unit())
	_hole_paint.set_shader_parameter(&"area", size)
	_hole_paint.set_shader_parameter(&"time", beat * 0.12 + pow(maxf(beat - BLOWS[2], 0.0), 2.0) * 0.09)
	_hole_paint.set_shader_parameter(&"presence", share(BLOWS[1], SWALLOW + 1.0) * (1.0 - share(GONE - 0.5, GONE)))
	_hole_paint.set_shader_parameter(&"hole", 0.04 + 0.9 * pow(share(GONE - 1.0, GONE), 3.0))
	_glass.queue_redraw()
	_words.queue_redraw()


func _draw_glass() -> void:
	var level := 0.0
	for when: float in BLOWS:
		if beat >= when:
			level += 1.0 + 0.7 * exp(-since(when) * 11.0)
	var middle := size / 2.0
	for shard: Shard in _shards:
		var gone := pow(clampf((beat - SWALLOW - shard.late) / (GONE - SWALLOW - shard.late - 0.1), 0.0, 1.0), 2.1)
		if gone >= 1.0:
			continue
		var away := shard.middle - middle
		var out := away + away.normalized() * level * (3.0 + 5.0 * absf(shard.spin)) * unit()
		out = out.rotated(gone * (3.4 + shard.spin)) * (1.0 - gone)
		var grow := (1.0 - gone * 0.92) * (1.0 - 0.012 * level)
		var place := Transform2D(level * 0.018 * shard.spin + gone * shard.spin * 9.0, Vector2.ONE * grow, 0.0, middle + out)
		var shape := place * shard.points
		if picture != null:
			_glass.draw_colored_polygon(shape, Color.WHITE.darkened(0.12 * level * absf(shard.spin) * 0.6), shard.places, picture)
		else:
			_glass.draw_colored_polygon(shape, Palette.SLATE)
		if level > 0.0:
			_glass.draw_polyline(shape + PackedVector2Array([shape[0]]), Color(1, 1, 1, 0.55), 1.5 * unit(), true)


func _draw_words() -> void:
	if beat < 0.0:
		return
	# One flash, for the first blow only.
	var flash := 1.0 - since(0.0) / 0.12
	if flash > 0.0 and not Preferences.calm:
		_words.draw_rect(Rect2(Vector2.ZERO, size), Color(Kit.CREAM, flash))
	for index: int in BLOWS.size():
		var age := since(BLOWS[index])
		var fade := clampf((SWALLOW + 0.3 - beat) / 0.6, 0.0, 1.0)
		if age < 0.0 or fade <= 0.0 or (index < BLOWS.size() - 1 and beat >= BLOWS[index + 1]):
			continue
		var at := PLACES[index] * size + tremble(age, 16.0 * unit())
		var grow := (1.0 + 1.3 * exp(-age * 17.0)) * (0.6 + 0.4 * fade)
		_burst(_words, at, 215.0 * unit() * grow, index)
		shout(_words, WORDS[index], at, 150.0 * unit(), LEANS[index], grow, Palette.STRIKE, Palette.INK, 0.05)


func _burst(on: Control, at: Vector2, far: float, index: int) -> void:
	for layer: Array in [[1.08, Palette.INK], [1.0, Palette.CLOCK], [0.8, Kit.CREAM]]:
		var shape := PackedVector2Array()
		for tip: int in 26:
			var reach := far * float(layer[0]) * ((1.0 + 0.25 * sin(tip * 4.7 + index)) if tip % 2 == 0 else 0.62)
			shape.append(at + Vector2.from_angle(TAU * tip / 26.0 + index) * reach * Vector2(1.25, 0.8))
		on.draw_colored_polygon(shape, layer[1])
