class_name Icons
extends RefCounted
## Pictograms drawn with one line of ink on a grid of 32. Each neighbourhood has the landmark
## that its scenery shows, so the border of the table and the city speak the same language.

const DRAWINGS: Dictionary[String, String] = {
	# Neighbourhoods
	"paranapiacaba": "M11 29V12H21V29M9 12L16 3L23 12ZM16 14V18L19 20M5 29H27",
	"vila_luzita": "M3 27V17Q16 -1 29 17V27M9 27V11M16 27V8M23 27V11M3 27H29",
	"capuava": "M6 28V7H10V28M13 28V3H17V28M20 28V17H29V28M20 21H29M4 28H30M6 13H10M13 10H17",
	"utinga": "M4 28V9H28V28M4 9L7 5H25L28 9M8 28V18H24V28M8 21H24M8 24H24M9 13H13M19 13H23",
	"santa_teresinha": "M3 28V17L16 9L29 17V28ZM16 9V2M13 5H19M13 28V20H19V28M8 28V19M24 28V19",
	"centro": "M9 29V7M13 29V4M17 29V4M21 29V4M25 29V7M9 11H25M9 17H25M9 23H25M5 29H29",
	"vila_assuncao": "M4 28V15L11 8L18 15V28ZM21 28V9L25 3L29 9V28ZM11 8V3M9 5H13M9 28V21H13V28",
	"jardim": "M16 29V17M16 17C5 19 3 9 10 8C10 1 21 1 22 8C30 9 27 19 16 17M16 22L21 18M9 29H23",
	# Companies
	"auto": "M3 23V16L8 14L11 8H22L26 14L29 16V23ZM8 14H26M8 23V26M24 23V26M7 18H10M22 18H25",
	"rail": "M8 24V6Q16 2 24 6V24ZM8 16H24M16 6V16M12 20H13M19 20H20M12 24L7 30M20 24L25 30",
	"mall": "M6 11H26L28 28H4ZM11 14V8Q16 0 21 8V14",
	"chemical": "M12 4H20M13 4V13L4 28H28L19 13V4M9 21H23",
	# Special spaces
	"start": "M4 12H17V5L29 16L17 27V20H4Z",
	"chance": "M6 9L18 4L27 24L15 29ZM13 13Q14 8 18 11T17 18M18 21V22",
	"city_event": "M18 2L6 18H14L11 30L26 12H18Z",
	"tax": "M4 27H28M6 27V13M12 27V13M20 27V13M26 27V13M3 13L16 4L29 13Z",
	"refund": "M3 9H29V24H3ZM16 12C11 12 11 21 16 21C21 21 21 12 16 12M7 13V20M25 13V20",
	"jail": "M5 4H27V28H5ZM10 4V28M16 4V28M22 4V28",
	"go_to_jail": "M10 3H22L29 10V22L22 29H10L3 22V10ZM9 16H23",
	"rest": "M16 5V29M3 15Q16 -4 29 15ZM10 29H22",
	# Tools and states
	"cards": "M4 10L14 7L18 23L8 26ZM16 6L27 9L23 25L19 24",
	"bank": "M4 27H28M6 27V13M12 27V13M20 27V13M26 27V13M3 13L16 4L29 13Z",
	"trade": "M4 11H24L19 6M28 21H8L13 26",
	"works": "M5 28L16 17M13 9L22 4L28 10L23 19ZM4 26L7 29",
	"history": "M16 5C2 5 2 27 16 27C30 27 30 5 16 5M16 10V17L21 20",
	"menu": "M5 9H27M5 16H27M5 23H27",
	"home": "M4 16L16 5L28 16M7 14V28H25V14M13 28V20H19V28",
	"shield": "M16 3L27 7V15Q26 24 16 29Q6 24 5 15V7ZM10 15L15 20L22 11",
	"lock": "M7 14H25V28H7ZM11 14V9Q16 1 21 9V14M16 19V23",
	"crane": "M9 29V4H27M9 9L16 4M22 4V13M18 13H26V18H18ZM5 29H14",
	"gossip": "M4 6H28V20H16L9 27V20H4ZM9 11H23M9 15H18",
	"strike": "M16 29V14M5 5H27V15H5ZM9 8L23 12M23 8L9 12",
	"inspector": "M13 5C3 5 3 21 13 21C23 21 23 5 13 5M20 19L28 28M10 13L12 15L17 10",
	"megaphone": "M4 13V20H9L23 27V6L9 13ZM27 12V21M9 20V27H13",
	"pass": "M4 9H28V14Q24 16 28 19V24H4V19Q8 16 4 14ZM19 9V24",
	"key": "M11 6C3 6 3 19 11 19C19 19 19 6 11 6M17 14L28 25M24 21L21 25M27 24L24 28",
	"bulb_off": "M10 20C2 12 9 3 16 3C23 3 30 12 22 20V24H10ZM12 28H20M4 4L28 29",
	"flood": "M8 15V7H24V15M4 18Q8 14 12 18T20 18T28 18M4 24Q8 20 12 24T20 24T28 24",
	"party": "M4 28L11 9L23 21ZM18 8L20 4M23 11L28 9M22 16L27 17M14 5L13 2",
	"road": "M10 29L14 4M22 29L18 4M16 8V11M16 15V18M16 22V26",
	"factory": "M3 28V14L10 18V14L17 18V14L24 18V28ZM24 18V6H28V28M3 28H28",
	"rate_up": "M4 24L12 15L18 20L28 7M20 7H28V15",
	"rate_down": "M4 8L12 17L18 12L28 25M20 25H28V17",
	"gift": "M4 13H28V28H4ZM16 13V28M16 13C8 13 9 4 16 11C23 4 24 13 16 13",
	"fine": "M6 4H22L27 9V28H6ZM10 13H22M10 18H22M10 23H17",
	"check": "M5 17L13 25L28 7",
	"cross": "M7 7L25 25M25 7L7 25",
	"plus": "M16 5V27M5 16H27",
	"minus": "M5 16H27",
	"left": "M21 5L9 16L21 27",
	"right": "M11 5L23 16L11 27",
	"off": "M4 13Q16 2 28 13M9 19Q16 12 23 19M16 25V26M5 28L27 4",
	"dice": "M5 5H27V27H5ZM11 11V12M21 11V12M16 16V17M11 21V22M21 21V22",
	"crown": "M4 25V10L11 16L16 6L21 16L28 10V25ZM4 25H28",
}
const CURVE := 8

static var _cache: Dictionary[String, Array] = {}


## Draws inside `area`, keeping the proportion.
static func draw(on: CanvasItem, title: String, area: Rect2, color: Color, weight := 2.6, fill := Color.TRANSPARENT) -> void:
	var side := minf(area.size.x, area.size.y)
	var scale_to_fit := side / 32.0
	var place := Transform2D(0.0, Vector2.ONE * scale_to_fit, 0.0, area.get_center() - Vector2.ONE * side / 2.0)
	for path: PackedVector2Array in _paths(title):
		var points := place * path
		if fill.a > 0.0 and path[0].is_equal_approx(path[-1]) and points.size() > 3:
			on.draw_colored_polygon(points.slice(0, -1), fill)
		on.draw_polyline(points, color, weight * scale_to_fit, true)
		for tip: Vector2 in [points[0], points[-1]]:
			on.draw_circle(tip, weight * scale_to_fit * 0.5, color, true, -1.0, true)


static func _paths(title: String) -> Array:
	if not _cache.has(title):
		_cache[title] = _parse(DRAWINGS[title])
	return _cache[title]


## Enough of the SVG path language for these drawings: M L H V Q T C Z.
static func _parse(text: String) -> Array:
	var paths: Array = []
	var pen := PackedVector2Array()
	var bend := Vector2.ZERO
	var tokens := RegEx.create_from_string("[A-Z]|-?[0-9.]+").search_all(text)
	var index := 0
	var command := ""
	# The position goes as an argument because a lambda keeps the value it was born with.
	var numbers := func(from: int, count: int) -> PackedFloat32Array:
		var values := PackedFloat32Array()
		for step: int in count:
			values.append(tokens[from + step].get_string().to_float())
		return values
	while index < tokens.size():
		var token := tokens[index].get_string()
		if token >= "A" and token <= "Z":
			command = token
			index += 1
			if command == "Z":
				pen.append(pen[0])
			if command in ["M", "Z"] and not pen.is_empty():
				paths.append(pen)
				pen = PackedVector2Array()
			continue
		var here := pen[-1] if not pen.is_empty() else Vector2.ZERO
		match command:
			"M", "L":
				var to: PackedFloat32Array = numbers.call(index, 2)
				pen.append(Vector2(to[0], to[1]))
				index += 2
				command = "L"
			"H":
				pen.append(Vector2(numbers.call(index, 1)[0], here.y))
				index += 1
			"V":
				pen.append(Vector2(here.x, numbers.call(index, 1)[0]))
				index += 1
			"Q", "T":
				var control := here * 2.0 - bend
				if command == "Q":
					var near: PackedFloat32Array = numbers.call(index, 2)
					control = Vector2(near[0], near[1])
					index += 2
				var end: PackedFloat32Array = numbers.call(index, 2)
				index += 2
				var target := Vector2(end[0], end[1])
				for step: int in range(1, CURVE + 1):
					var share := float(step) / CURVE
					pen.append(here.lerp(control, share).lerp(control.lerp(target, share), share))
				bend = control
			"C":
				var all: PackedFloat32Array = numbers.call(index, 6)
				index += 6
				for step: int in range(1, CURVE + 1):
					pen.append(here.bezier_interpolate(Vector2(all[0], all[1]), Vector2(all[2], all[3]), Vector2(all[4], all[5]), float(step) / CURVE))
	if not pen.is_empty():
		paths.append(pen)
	return paths
