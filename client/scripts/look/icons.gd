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
	"cleaning": "M9 29V19L13 14H19L23 19V29ZM13 14V9M19 14V9M11 4H20L24 9H11ZM22 9Q21 12 24 14M8 4L4 2M8 6.5H3M8 9L4 11M13 22H19",
	"rail": "M8 24V6Q16 2 24 6V24ZM8 16H24M16 6V16M12 20H13M19 20H20M12 24L7 30M20 24L25 30",
	"mall": "M6 11H26L28 28H4ZM11 14V8Q16 0 21 8V14",
	"food": "M16 3Q20 3 22 8Q24 14 29 21Q31 28 24 28Q16 26 8 28Q1 28 3 21Q8 14 10 8Q12 3 16 3ZM16 18V9M16 18L9 23M16 18L23 23",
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
	"auto": "M3 23V16L8 14L11 8H22L26 14L29 16V23ZM8 14H26M8 23V26M24 23V26M7 18H10M22 18H25",
	"cards": "M4 10L14 7L18 23L8 26ZM16 6L27 9L23 25L19 24",
	"bank": "M4 27H28M6 27V13M12 27V13M20 27V13M26 27V13M3 13L16 4L29 13Z",
	"trade": "M4 11H24L19 6M28 21H8L13 26",
	"works": "M5 28L16 17M13 9L22 4L28 10L23 19ZM4 26L7 29",
	"history": "M16 5C2 5 2 27 16 27C30 27 30 5 16 5M16 10V17L21 20",
	"menu": "M5 9H27M5 16H27M5 23H27",
	"home": "M4 16L16 5L28 16M7 14V28H25V14M13 28V20H19V28",
	"shield": "M16 3L27 7V15Q26 24 16 29Q6 24 5 15V7ZM10 15L15 20L22 11",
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
	"plus": "M12 4H20V12H28V20H20V28H12V20H4V12H12Z",
	"enter": "M13 4L27 3V29L13 27ZM3 13H9V9L16 16L9 23V19H3Z",
	"enter_cut": "M22 16V17",
	"mask": "M3 5Q16 10 29 5V15Q28 26 16 30Q4 26 3 15Z",
	"mask_cut": "M8 14Q10 11 13 14ZM19 14Q22 11 24 14ZM9 20Q16 24 23 20Q16 28 9 20Z",
	"gear": "M13.2 6.8L13.4 2.4L18.6 2.4L18.8 6.8L20.5 7.5L23.7 4.6L27.4 8.3L24.5 11.5L25.2 13.2L29.6 13.4L29.6 18.6L25.2 18.8L24.5 20.5L27.4 23.7L23.7 27.4L20.5 24.5L18.8 25.2L18.6 29.6L13.4 29.6L13.2 25.2L11.5 24.5L8.3 27.4L4.6 23.7L7.5 20.5L6.8 18.8L2.4 18.6L2.4 13.4L6.8 13.2L7.5 11.5L4.6 8.3L8.3 4.6L11.5 7.5Z",
	"gear_cut": "M16 12C10.7 12 10.7 20 16 20C21.3 20 21.3 12 16 12Z",
	"star": "M16.0 3.5L19.4 12.3L28.8 12.8L21.5 18.8L23.9 27.9L16.0 22.8L8.1 27.9L10.5 18.8L3.2 12.8L12.6 12.3Z",
	"exit": "M18 6H5V26H18M11 16H26M20 9L27 16L20 23",
	"person": "M16 3C9 3 9 15 16 15C23 15 23 3 16 3ZM4 29Q4 18 16 18Q28 18 28 29Z",
	"people": "M16 6C11 6 11 15 16 15C21 15 21 6 16 6ZM7 28Q7 17 16 17Q25 17 25 28ZM6 9C3 9 3 15 6 15C9 15 9 9 6 9ZM1 24Q1 17 6 17L8 18Q5 21 5 24ZM26 9C23 9 23 15 26 15C29 15 29 9 26 9ZM31 24Q31 17 26 17L24 18Q27 21 27 24Z",
	"network": "M12 3H20V10H12ZM3 22H10V29H3ZM12 22H20V29H12ZM22 22H29V29H22ZM16 10V22M6 22V16H26V22",
	"music": "M11 25V7L26 4V22M11 11L26 8M11 25C11 21 3 21 3 25C3 29 11 29 11 25ZM26 22C26 18 18 18 18 22C18 26 26 26 26 22Z",
	"search": "M13 4C1 4 1 22 13 22C25 22 25 4 13 4M20 20L29 29",
	"code": "M10 8L2 16L10 24M22 8L30 16L22 24M19 5L13 27",
	"chair": "M6 4V19M26 4V19M4 19H28M6 6H26M6 10H26M7 19L25 29M25 19L7 29",
	"palette": "M16 3C4 3 1 14 4 21C7 28 14 31 16 27C18 23 13 22 18 20C22 18 30 21 30 14C30 7 23 3 16 3Z",
	"palette_cut": "M9 14V14.2M13 8.5V8.7M20 8V8.2M25 13V13.2",
	"gamepad": "M9 8H23Q29 8 30 18Q31 27 27 27Q24 27 21 21H11Q8 27 5 27Q1 27 2 18Q3 8 9 8Z",
	"gamepad_cut": "M10 11V18M6.5 14.5H13.5M21 12.5V12.7M24.5 16.5V16.7",
	"doc": "M7 3H20L26 9V29H7Z",
	"doc_cut": "M11 14H22M11 19H22M11 24H18",
	"play": "M8 4L27 16L8 28Z",
	"back": "M14 5L3 16L14 27V20H29V12H14Z",
	"screen": "M3 5H29V22H3ZM16 22V28M10 28H22",
	"sound": "M3 12H9L17 5V27L9 20H3ZM21 11Q25 16 21 21M25 7Q32 16 25 25",
	"resize": "M5 14V5H14M5 5L27 27M27 18V27H18",
	"sync": "M27 13Q25 5 16 5Q9 5 6 11M6 4V11H13M5 19Q7 27 16 27Q23 27 26 21M26 28V21H19",
	"layers": "M16 4L29 11L16 18L3 11ZM3 17L16 24L29 17M3 22L16 29L29 22",
	"board": "M4 4H12V12H4ZM20 4H28V12H20ZM12 12H20V20H12ZM4 20H12V28H4ZM20 20H28V28H20ZM4 4H28V28H4V4.1",
	"sparkle": "M16 2Q18 14 30 16Q18 18 16 30Q14 18 2 16Q14 14 16 2Z",
	"undo": "M7 4V13H16M7 13Q12 5 19 6Q28 8 27 17Q26 27 16 27Q9 27 6 21",
	"motion": "M3 9H14M3 16H10M3 23H14M19 6L29 16L19 26",
	"arm": "M5 27Q3 17 9 11L11 4H18L17 10L13 12V16Q20 11 27 16Q31 23 25 27Z",
	"rook": "M7 4H12V8H14V4H18V8H20V4H25V12H22V22L26 28H6L10 22V12H7Z",
	"medal": "M16 2C6 2 6 19 16 19C26 19 26 2 16 2ZM10 18L7 30L16 25L25 30L22 18",
	"bulb": "M16 3C5 3 5 15 11 20V25H21V20C27 15 27 3 16 3ZM12 29H20",
	"gem": "M9 5H23L30 13L16 29L2 13Z",
	"gem_cut": "M3 13H29M10 6L12 13L16 27L20 13L22 6",
	"bag": "M12 3H20L18 8Q28 14 27 23Q26 29 16 29Q6 29 5 23Q4 14 14 8Z",
	"bag_cut": "M19 14Q13 12 13 16Q14 19 18 19Q20 23 13 22M16 12V24",
	"crown": "M3 26L2 9L10 16L16 5L22 16L30 9L29 26Z",
	"check": "M5 17L13 25L28 7",
	"left": "M21 5L9 16L21 27",
	"right": "M11 5L23 16L11 27",
	"dice": "M5 5H27V27H5ZM11 11V12M21 11V12M16 16V17M11 21V22M21 21V22",
}
const CURVE := 8
## In the heavy version these are strokes, and the others are filled.
const LINED: Array[String] = ["exit", "network", "search", "code", "chair", "key", "home", "screen", "resize", "sync", "layers", "undo", "motion", "menu", "dice", "gossip", "check", "trade", "mall", "megaphone", "history", "crane", "bank", "rate_up", "rate_down", "music"]
## Filled ones that also have strokes of their own.
const STROKES: Dictionary[String, float] = {"sound": 3.0, "board": 2.0, "medal": 2.6, "bulb": 2.6}
const CARVED: Dictionary[String, float] = {"palette": 5.0, "gamepad": 3.0, "doc": 2.6}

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


## The heavier version for large keys: closed shapes filled, and what is carved in them, if
## anything, in the colour of the ground.
static func draw_solid(on: CanvasItem, title: String, area: Rect2, color: Color, ground: Color) -> void:
	var is_lined := title in LINED
	draw(on, title, area, color, 3.6 if is_lined else float(STROKES.get(title, 1.0)), Color.TRANSPARENT if is_lined else color)
	if DRAWINGS.has(title + "_cut"):
		draw(on, title + "_cut", area, ground, CARVED.get(title, 1.6), ground)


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
