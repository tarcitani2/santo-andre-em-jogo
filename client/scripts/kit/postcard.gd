class_name Postcard
extends Control
## The left side of a wide frame: red sky and a place of the city at the foot, with the right
## edge torn. The sky of the picture melts into the drawn one.

## Torn edge from top to bottom, as shares of the frame.
var tear: Array[Vector2] = []
## Which picture of Places, how tall it is as a share of the frame, and which point of its width
## stands at `at_x`.
var place := 0
var tall := 0.66
var focus_x := 0.5
var at_x := 0.2

var _of: Frame


static func create(of: Frame, place_: int, tear_: Array[Vector2]) -> Postcard:
	var card := Postcard.new()
	card._of = of
	card.place = place_
	card.tear = tear_
	card.set_anchors_preset(PRESET_FULL_RECT)
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	of.add_child(card)
	# Over the paper and under everything else.
	of.move_child(card, 0)
	return card


func _draw() -> void:
	var edge := PackedVector2Array()
	for point: Vector2 in tear:
		edge.append(point * size)
	var area := Geometry2D.intersect_polygons(PackedVector2Array([Vector2.ZERO]) + edge + PackedVector2Array([Vector2(0, size.y)]), _of.paper())[0]
	draw_colored_polygon(area, Palette.STRIKE)
	var sun := Vector2(size.x * at_x, size.y * 0.42)
	for ray: int in 14:
		var angle := TAU * ray / 14.0
		for part: PackedVector2Array in Geometry2D.intersect_polygons(PackedVector2Array([sun, sun + Vector2.from_angle(angle) * size.x, sun + Vector2.from_angle(angle + 0.2) * size.x]), area):
			draw_colored_polygon(part, Palette.DEBT)
	_draw_place(area)
	for part: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(edge, _of.paper()):
		draw_polyline(part, Palette.INK, 4.0, true)


func _draw_place(area: PackedVector2Array) -> void:
	var picture := Places.picture(place)
	var side := picture.get_size() * (size.y * tall / picture.get_height())
	var at := Vector2(size.x * at_x - side.x * focus_x, size.y * 0.96 - side.y)
	var melt := size.y * 0.16
	for band: Array in [[at.y, at.y + melt, true], [at.y + melt, size.y, false]]:
		var strip := PackedVector2Array([Vector2(0, band[0]), Vector2(size.x, band[0]), Vector2(size.x, band[1]), Vector2(0, band[1])])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(strip, area):
			var places := PackedVector2Array()
			var tints := PackedColorArray()
			for point: Vector2 in part:
				places.append((point - at) / side)
				tints.append(Color(1, 1, 1, clampf((point.y - at.y) / melt, 0.0, 1.0) if band[2] else 1.0))
			draw_polygon(part, tints, places, picture)
