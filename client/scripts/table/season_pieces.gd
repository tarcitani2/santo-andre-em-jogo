class_name SeasonPieces
extends Control
## The things of the holiday around the board, in one of two layers: near, almost sharp, and far,
## out of focus. They keep to the corners and gutters that the board and the HUD leave free.

const SOFT := preload("res://shaders/soft.gdshader")
const CORD := Color("3a2415")
const SHADOW := Color(0.08, 0.04, 0.02, 0.34)
const BLUR_NEAR := 0.9
const BLUR_FAR := 2.6
## Where each thing lies, from the corner that its sign points to. On a square screen the board takes
## the right side, and the second place is the one that counts.
const PLACES: Dictionary[String, Array] = {
	"canto": [Vector2(100, -96)],
	"a": [Vector2(-104, 196), Vector2(66, -340)],
	"b": [Vector2(-98, -150), Vector2(150, -248)],
}
## How large, and how turned.
const SIZES: Dictionary[String, Vector2] = {"canto": Vector2(176, 0.0), "a": Vector2(104, 0.1), "b": Vector2(96, -0.12)}
const CRUMBS: Array[Vector2] = [
	Vector2(238, 132), Vector2(272, 186), Vector2(230, 248), Vector2(264, 318), Vector2(236, 392), Vector2(262, 458),
	Vector2(228, 520), Vector2(248, 596), Vector2(-66, 92), Vector2(-128, 286), Vector2(-86, 268), Vector2(-122, 420), Vector2(-76, 446), Vector2(-62, 640),
]
const CRUMB := 21.0
const LOOP := 168.0
const SAG := 17.0
const FLAG := 30.0
const FLAG_GAP := 37.0
const LOOSE_GAP := 25.0
const BAND := 30.0
## The balloons of the year, in the strip between my card and the round, over the heads of the pawns.
const YEAR_AT := Vector2(352, 33)
const BALLOON := 57.0
const BALLOON_GAP := 38.0

## The corners of the board, which nothing may cover.
var board := PackedVector2Array()

var _is_far := false
## On the first screen there is only what hangs, and nothing lies on a table.
var _has_table := true


func _init(is_far: bool, has_table := true) -> void:
	_is_far = is_far
	_has_table = has_table
	mouse_filter = MOUSE_FILTER_IGNORE
	show_behind_parent = true
	texture_repeat = TEXTURE_REPEAT_ENABLED
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_preset(PRESET_FULL_RECT)
	var paint := ShaderMaterial.new()
	paint.shader = SOFT
	material = paint


func _draw() -> void:
	if Season.shown() == Season.NONE:
		return
	# The blur is the same in a small window and in a large one.
	var zoom := get_viewport().get_stretch_transform().get_scale().x
	(material as ShaderMaterial).set_shader_parameter(&"radius", (BLUR_FAR if _is_far else BLUR_NEAR) * zoom)
	var hanging := Season.pieces("pende")
	if not hanging.is_empty():
		if Season.shown() in Season.LOOSE:
			_let_fall(hanging)
		else:
			_hang(hanging)
	if not _has_table:
		return
	if _is_far:
		_scatter(Season.pieces("solto"))
		return
	var band := Season.piece("faixa")
	if band != null:
		_surround(band)
	for name: String in PLACES:
		var picture := Season.piece(name)
		if picture == null:
			continue
		for place: Vector2 in PLACES[name]:
			if _is_free(_from_corner(place), SIZES[name].x * 0.4):
				_lay(picture, _from_corner(place), SIZES[name].x, SIZES[name].y)
				break
	if Season.shown() == Season.NEW_YEAR:
		_welcome(Season.new_year(Time.get_date_dict_from_system()))


func _from_corner(place: Vector2) -> Vector2:
	return Vector2(place.x if place.x >= 0.0 else size.x + place.x, place.y if place.y >= 0.0 else size.y + place.y)


func _is_free(at: Vector2, reach: float) -> bool:
	if board.is_empty():
		return true
	if Geometry2D.is_point_in_polygon(at, board):
		return false
	for index: int in board.size():
		var nearest := Geometry2D.get_closest_point_to_segment(at, board[index], board[(index + 1) % board.size()])
		if nearest.distance_to(at) < reach:
			return false
	return true


## `height` is the one of the picture; `at` is its middle.
func _lay(picture: Texture2D, at: Vector2, height: float, angle: float, drop := 5.0) -> void:
	var box := picture.get_size() * height / picture.get_height()
	for is_shadow: bool in [true, false]:
		draw_set_transform(at + (Vector2(0.8, 1.0) * drop if is_shadow else Vector2.ZERO), angle)
		draw_texture_rect(picture, Rect2(box / -2.0, box), false, SHADOW if is_shadow else Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func _scatter(crumbs: Array[Texture2D]) -> void:
	for index: int in CRUMBS.size() if not crumbs.is_empty() else 0:
		if not _is_free(_from_corner(CRUMBS[index]), CRUMB * 0.6):
			continue
		var grown := CRUMB * (1.0 + 0.22 * sin(index * 5.1))
		_lay(crumbs[index % crumbs.size()], _from_corner(CRUMBS[index]), grown, index * 2.4, 3.0)


## Flags on a cord that goes from side to side.
func _hang(flags: Array[Texture2D]) -> void:
	var loops := maxi(1, roundi(size.x / LOOP))
	var step := size.x / loops
	var shift := 0.5 if _is_far else 0.0
	var sag := SAG * (1.7 if _is_far else 1.0)
	var height := func(x: float) -> float: return sag * absf(sin(PI * (x / step + shift))) - 3.0
	var cord := PackedVector2Array()
	for point: int in int(size.x / 8.0) + 2:
		cord.append(Vector2(point * 8.0, height.call(point * 8.0)))
	var total := int(size.x / FLAG_GAP) + 1
	for index: int in total:
		# Behind, only some, between the ones in front.
		if _is_far and index % 3 != 1:
			continue
		var x := (index + (0.9 if _is_far else 0.4)) * FLAG_GAP
		var flag := flags[index % flags.size()]
		var box := flag.get_size() * FLAG / flag.get_width()
		var slope := atan((height.call(x + 4.0) - height.call(x - 4.0)) / 8.0)
		var tall := Vector2(0.0, box.y / 2.0).rotated(slope)
		_lay(flag, Vector2(x, height.call(x)) + tall, box.y, slope, 4.0)
	draw_polyline(cord, CORD, 2.2, true)


## Curls and ribbons, each one of its own length, and none as low as the head of a pawn on the first row.
func _let_fall(curls: Array[Texture2D]) -> void:
	for index: int in int(size.x / LOOSE_GAP) + 1:
		if _is_far == (index % 3 != 1):
			continue
		var tall := 52.0 + 13.0 * sin(index * 2.3)
		var x := (index + 0.4) * LOOSE_GAP
		_lay(curls[index % curls.size()], Vector2(x, tall / 2.0 - 5.0), tall, 0.07 * sin(index * 1.7), 4.0)


## A band along the four edges.
func _surround(band: Texture2D) -> void:
	var share := BAND / band.get_height()
	var corners: Array[Vector2] = [Vector2(0, size.y), Vector2(size.x, 0), Vector2.ZERO, size]
	for side: int in 4:
		var is_wide := side >= 2
		draw_set_transform(corners[side], [-PI / 2.0, PI / 2.0, 0.0, PI][side], Vector2.ONE * share)
		draw_texture_rect(band, Rect2(0.0, 0.0, (size.x if is_wide else size.y) / share, band.get_height()), true)
	draw_set_transform(Vector2.ZERO)


## One balloon for each number of the year, held by its string.
func _welcome(year: int) -> void:
	var numbers := str(year)
	for index: int in numbers.length():
		var picture := Season.piece("n" + numbers[index])
		if picture == null:
			continue
		var at := YEAR_AT + Vector2(index * BALLOON_GAP, 3.0 * sin(index * 2.1))
		draw_line(Vector2(at.x, 0.0), at - Vector2(0.0, BALLOON * 0.36), CORD, 2.0, true)
		_lay(picture, at, BALLOON, 0.08 * sin(index * 2.9 + 1.0))
