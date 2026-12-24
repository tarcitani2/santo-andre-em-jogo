extends SceneTree
## Draws "Cartaz", the brush lettering of the game, and writes client/fonts/cartaz.ttf,
## the icon of the game and the icon of the installer.
## Every letter is a skeleton swept by a flat brush, as a sign painter would do it.
## Run: .\dev.cmd art

const OUTPUT := "res://fonts/cartaz.ttf"
const ICON := "res://icon.svg"
const WINDOWS_ICON := "res://icon.ico"
const ICON_SIZES: Array[int] = [256, 64, 48, 32, 16]
const FAMILY := "Cartaz Santo Andre"
const UNITS := 1000
const CAP := 600.0
const ASCENT := 900
const DESCENT := 260
const BASELINE_LIFT := 52.0
const SLANT := 0.09
const BRUSH_WIDTH := 142.0
const BRUSH_DEPTH := 46.0
const BRUSH_ANGLE := 0.47
const CURVE_STEPS := 12
const SIDE_BEARING := 32.0

## Skeletons in a box CAP units high. M moves, L draws a line, C draws a curve.
const SKELETONS: Dictionary[String, String] = {
	"A": "M0 0 L205 600 L400 0 M75 190 L330 200",
	"B": "M20 0 L10 600 C190 625 300 580 295 465 C290 350 170 325 20 322 C220 322 345 280 340 160 C335 20 190 -15 20 5",
	"C": "M350 490 C320 580 260 612 200 610 C70 605 0 470 0 300 C0 120 75 -12 205 -10 C285 -8 335 40 360 110",
	"D": "M20 5 L10 600 C250 620 375 490 375 300 C375 100 250 -20 20 5",
	"E": "M320 600 L15 590 L20 0 L335 10 M20 315 L270 320",
	"F": "M325 600 L15 590 L20 -5 M20 295 L275 300",
	"G": "M350 495 C320 580 260 612 200 610 C70 605 0 470 0 300 C0 120 75 -12 205 -10 C290 -8 350 40 362 120 L365 265 L215 262",
	"H": "M10 600 L15 0 M370 605 L372 -5 M15 300 L370 310",
	"I": "M15 600 L20 0",
	"J": "M235 600 L240 170 C240 45 180 -12 110 -10 C50 -8 10 30 0 95",
	"K": "M10 600 L15 0 M350 600 L25 270 M130 370 L375 -5",
	"L": "M10 600 L15 5 L315 12",
	"M": "M0 0 L35 600 L245 160 L455 600 L490 0",
	"N": "M10 0 L15 600 L365 0 L370 605",
	"O": "M205 612 C70 612 0 470 0 300 C0 130 70 -12 205 -12 C340 -12 410 130 410 300 C410 470 340 612 205 612",
	"P": "M20 -5 L10 600 C210 625 335 575 330 430 C325 285 190 250 20 265",
	"Q": "M205 612 C70 612 0 470 0 300 C0 130 70 -12 205 -12 C340 -12 410 130 410 300 C410 470 340 612 205 612 M235 150 L405 -50",
	"R": "M20 -5 L10 600 C205 625 325 580 320 445 C315 310 190 285 20 292 M160 290 L355 -5",
	"S": "M325 500 C290 585 230 612 175 610 C75 607 15 550 15 460 C15 355 105 330 180 302 C265 270 340 240 340 145 C340 40 260 -12 170 -10 C85 -8 25 30 0 105",
	"T": "M0 592 L385 604 M195 595 L195 -5",
	"U": "M10 600 L12 190 C15 55 90 -12 190 -12 C290 -12 365 55 368 190 L370 605",
	"V": "M0 600 L195 0 L385 605",
	"W": "M0 600 L125 0 L270 450 L410 0 L540 605",
	"X": "M10 600 L365 0 M360 605 L0 -5",
	"Y": "M0 600 L185 280 L370 605 M185 280 L185 -5",
	"Z": "M10 595 L350 600 L0 5 L365 10",
	"0": "M185 612 C60 612 0 470 0 300 C0 130 60 -12 185 -12 C310 -12 370 130 370 300 C370 470 310 612 185 612",
	"1": "M0 455 L145 600 L148 -5",
	"2": "M10 470 C35 570 105 612 180 610 C285 607 340 540 330 440 C318 310 120 160 0 5 L355 12",
	"3": "M15 520 C60 590 115 612 175 610 C275 607 325 550 320 470 C315 370 235 325 130 322 C250 320 340 265 340 160 C340 45 255 -12 160 -10 C85 -8 25 30 0 95",
	"4": "M255 -5 L262 600 L0 185 L375 192",
	"5": "M325 600 L55 592 L30 335 C80 380 130 392 180 388 C285 380 345 300 342 190 C338 60 255 -12 155 -10 C80 -8 25 30 0 90",
	"6": "M300 570 C240 620 165 615 110 545 C35 450 0 330 0 215 C0 65 75 -12 180 -12 C285 -12 350 65 350 180 C350 295 285 362 190 362 C95 362 25 300 5 200",
	"7": "M0 590 L355 600 C255 420 165 220 125 -5",
	"8": "M180 325 C80 335 25 385 25 465 C25 555 90 612 180 612 C270 612 335 555 335 465 C335 385 280 335 180 325 C70 312 0 250 0 155 C0 50 75 -12 180 -12 C285 -12 360 50 360 155 C360 250 290 312 180 325",
	"9": "M55 30 C115 -20 190 -15 245 55 C320 150 355 270 355 385 C355 535 280 612 175 612 C70 612 5 535 5 420 C5 305 70 238 165 238 C260 238 330 300 350 400",
	".": "M0 8 L45 0", ",": "M45 15 L5 -120", ":": "M15 340 L45 335 M10 5 L40 0", ";": "M35 340 L65 335 M50 15 L10 -120",
	"!": "M35 610 L15 200 M5 5 L35 0", "?": "M0 490 C25 575 85 612 155 610 C250 607 305 550 300 465 C293 350 155 325 145 185 M130 5 L160 0",
	"-": "M0 260 L190 268", "+": "M0 285 L300 293 M150 435 L150 140", "/": "M0 -60 L260 660", "=": "M0 390 L280 398 M0 190 L280 198",
	"(": "M140 700 C-15 520 -15 90 140 -90", ")": "M0 700 C155 520 155 90 0 -90",
	"%": "M95 610 C35 610 5 560 5 490 C5 420 35 370 95 370 C155 370 185 420 185 490 C185 560 155 610 95 610 M420 610 L60 -10 M385 230 C325 230 295 180 295 110 C295 40 325 -10 385 -10 C445 -10 475 40 475 110 C475 180 445 230 385 230",
	"$": "M325 480 C290 565 230 588 175 586 C75 583 15 535 15 455 C15 355 105 330 180 302 C265 270 340 240 340 150 C340 55 260 14 170 16 C85 18 25 50 0 120 M175 715 L172 -110",
	"&": "M390 10 L70 440 C30 520 80 612 165 610 C255 607 285 520 230 440 C170 360 0 320 0 160 C0 50 75 -12 170 -10 C290 -7 360 110 380 240",
	"\"": "M10 620 L5 480 M130 620 L125 480", "'": "M10 620 L5 480",
	"ª": "M0 330 L110 600 L215 330 M45 415 L175 420", "º": "M105 605 C35 605 0 540 0 465 C0 390 35 325 105 325 C175 325 210 390 210 465 C210 540 175 605 105 605",
}
const MARKS: Dictionary[String, String] = {
	"acute": "M-25 745 L75 835", "grave": "M-75 835 L25 745", "circumflex": "M-95 745 L0 835 L95 745",
	"tilde": "M-120 765 C-70 850 -35 830 0 795 C35 760 75 745 120 825", "diaeresis": "M-85 795 L-60 792 M65 795 L90 792",
	"cedilla": "M10 -20 L-10 -95 C60 -90 85 -140 50 -180 C25 -205 -20 -205 -55 -185",
}
const ACCENTED: Dictionary[String, Array] = {
	"Á": ["A", "acute"], "À": ["A", "grave"], "Â": ["A", "circumflex"], "Ã": ["A", "tilde"],
	"É": ["E", "acute"], "Ê": ["E", "circumflex"], "Í": ["I", "acute"], "Ó": ["O", "acute"],
	"Ô": ["O", "circumflex"], "Õ": ["O", "tilde"], "Ú": ["U", "acute"], "Ü": ["U", "diaeresis"], "Ç": ["C", "cedilla"],
}
const MARK_SCALE := 0.62


class Glyph:
	var advance: int = 0
	var contours: Array[PackedVector2Array] = []


var _random := RandomNumberGenerator.new()


func _init() -> void:
	var glyphs: Array[Glyph] = [_missing(), _space()]
	var codes: Dictionary[int, int] = {32: 1, 160: 1}
	for letter: String in SKELETONS:
		_register(letter, _draw_letter(letter, ""), glyphs, codes)
	for letter: String in ACCENTED:
		_register(letter, _draw_letter(ACCENTED[letter][0], ACCENTED[letter][1]), glyphs, codes)
	for pair: Array in [["–", "-"], ["—", "-"], ["’", "'"], ["“", "\""], ["”", "\""]]:
		codes[String(pair[0]).unicode_at(0)] = codes[String(pair[1]).unicode_at(0)]
	_store(OUTPUT, _font_file(glyphs, codes))
	print("%s: %d desenhos" % [OUTPUT, glyphs.size()])
	_write_icons(glyphs[codes["S".unicode_at(0)]], glyphs[codes["A".unicode_at(0)]])
	quit()


## A poster with the initials, taped to a street plate.
func _write_icons(first: Glyph, second: Glyph) -> void:
	var letters := ""
	var left := 0
	for glyph: Glyph in [first, second]:
		for contour: PackedVector2Array in glyph.contours:
			for index: int in contour.size():
				letters += "%s%d %d" % ["M" if index == 0 else "L", left + int(contour[index].x), -int(contour[index].y)]
			letters += "Z"
		left += glyph.advance - 30
	var drawing := """<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">
<rect x="6" y="6" width="244" height="244" rx="44" fill="#12307a"/>
<rect x="17" y="17" width="222" height="222" rx="34" fill="none" stroke="#ffffff" stroke-width="7"/>
<path d="M36 62L222 48L228 194L42 210Z" fill="#0c1f4f" opacity="0.55" transform="translate(5 8)"/>
<path d="M36 62L222 48L228 194L42 210Z" fill="#ffd60a"/>
<path transform="translate(47 184) rotate(-4.5) scale(%.4f)" fill="#d81e2c" fill-rule="evenodd" d="%s"/>
</svg>
""" % [162.0 / left, letters]
	_store(ICON, drawing.to_utf8_buffer())
	var pictures: Array[PackedByteArray] = []
	for side: int in ICON_SIZES:
		var image := Image.new()
		image.load_svg_from_string(drawing, side / 256.0)
		pictures.append(image.save_png_to_buffer())
	var out := StreamPeerBuffer.new()
	for value: int in [0, 1, pictures.size()]:
		out.put_u16(value)
	var start := 6 + pictures.size() * 16
	for index: int in pictures.size():
		for value: int in [ICON_SIZES[index] % 256, ICON_SIZES[index] % 256, 0, 0]:
			out.put_u8(value)
		out.put_u16(1)
		out.put_u16(32)
		out.put_u32(pictures[index].size())
		out.put_u32(start)
		start += pictures[index].size()
	for picture: PackedByteArray in pictures:
		out.put_data(picture)
	_store(WINDOWS_ICON, out.data_array)
	print("%s e %s" % [ICON, WINDOWS_ICON])


func _store(path: String, content: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(content)
	file.close()


## Capitals only, as on a real poster. Lowercase shares the drawing.
func _register(letter: String, glyph: Glyph, glyphs: Array[Glyph], codes: Dictionary[int, int]) -> void:
	codes[letter.unicode_at(0)] = glyphs.size()
	codes[letter.to_lower().unicode_at(0)] = glyphs.size()
	glyphs.append(glyph)


func _space() -> Glyph:
	var glyph := Glyph.new()
	glyph.advance = 250
	return glyph


func _missing() -> Glyph:
	var glyph := Glyph.new()
	glyph.advance = 420
	glyph.contours = [PackedVector2Array([Vector2(60, 0), Vector2(60, 700), Vector2(360, 700), Vector2(360, 0)])]
	return glyph


func _draw_letter(base: String, mark: String) -> Glyph:
	_random.seed = hash(base)
	var paths := _parse(SKELETONS[base])
	var bounds := Rect2(paths[0][0], Vector2.ZERO)
	for path: PackedVector2Array in paths:
		for point: Vector2 in path:
			bounds = bounds.expand(point)
	var shape := Shape.new()
	for path: PackedVector2Array in paths:
		_sweep(path, 1.0, shape)
	if not mark.is_empty():
		var middle := bounds.get_center().x
		for path: PackedVector2Array in _parse(MARKS[mark]):
			var moved := PackedVector2Array()
			for point: Vector2 in path:
				moved.append(point + Vector2(middle, 0.0))
			_sweep(moved, MARK_SCALE, shape)
	return _finish(shape)


func _finish(shape: Shape) -> Glyph:
	var glyph := Glyph.new()
	var left := INF
	var right := -INF
	for contour: PackedVector2Array in shape.outers:
		for point: Vector2 in contour:
			left = minf(left, point.x)
			right = maxf(right, point.x)
	glyph.advance = roundi(right - left + SIDE_BEARING * 2.0)
	var tilt := _random.randf_range(-0.012, 0.012)
	for contour: PackedVector2Array in shape.outers + shape.holes:
		var points := PackedVector2Array()
		for point: Vector2 in contour:
			var placed := Vector2(point.x - left + SIDE_BEARING, point.y + BASELINE_LIFT).rotated(tilt)
			placed.x += placed.y * SLANT - 20.0
			points.append(placed.round())
		glyph.contours.append(points)
	return glyph


## A filled region with holes, grown one convex piece at a time.
class Shape:
	var outers: Array[PackedVector2Array] = []
	var holes: Array[PackedVector2Array] = []

	func add(piece: PackedVector2Array) -> void:
		holes = _without(holes, piece)
		var apart: Array[PackedVector2Array] = []
		for outer: PackedVector2Array in outers:
			var merged := Geometry2D.merge_polygons(outer, piece)
			var filled := merged.filter(func(item: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(item))
			if filled.size() > 1:
				apart.append(outer)
				continue
			piece = filled[0]
			for item: PackedVector2Array in merged:
				if Geometry2D.is_polygon_clockwise(item):
					holes.append(item)
		apart.append(piece)
		outers = apart

	## Dry bristles: thin cuts that reach the edge of the stroke.
	func cut(piece: PackedVector2Array) -> void:
		holes = _without(holes, piece)
		var left: Array[PackedVector2Array] = []
		for outer: PackedVector2Array in outers:
			for item: PackedVector2Array in Geometry2D.clip_polygons(outer, piece):
				if Geometry2D.is_polygon_clockwise(item):
					holes.append(item)
				elif _area(item) > 260.0:
					left.append(item)
		outers = left

	## Clipping returns filled polygons, so holes need their direction back.
	func _without(regions: Array[PackedVector2Array], piece: PackedVector2Array) -> Array[PackedVector2Array]:
		var left: Array[PackedVector2Array] = []
		for region: PackedVector2Array in regions:
			for item: PackedVector2Array in Geometry2D.clip_polygons(region, piece):
				if not Geometry2D.is_polygon_clockwise(item):
					item.reverse()
				left.append(item)
		return left

	func _area(points: PackedVector2Array) -> float:
		var total := 0.0
		for index: int in points.size():
			total += points[index].cross(points[(index + 1) % points.size()])
		return absf(total) / 2.0


func _brush(scale: float) -> PackedVector2Array:
	var half := Vector2(BRUSH_WIDTH, BRUSH_DEPTH) * scale / 2.0
	var soft := half.y * 0.55
	var points := PackedVector2Array()
	for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		var tip := half * corner
		points.append((tip - Vector2(soft * corner.x, 0.0)).rotated(BRUSH_ANGLE))
		points.append((tip - Vector2(0.0, soft * corner.y)).rotated(BRUSH_ANGLE))
	return Geometry2D.convex_hull(points)


func _sweep(path: PackedVector2Array, scale: float, shape: Shape) -> void:
	var brush := _brush(scale)
	for index: int in path.size() - 1:
		var points := PackedVector2Array()
		for corner: Vector2 in brush:
			points.append(corner + path[index])
			points.append(corner + path[index + 1])
		var hull := Geometry2D.convex_hull(points)
		hull.remove_at(hull.size() - 1)
		if Geometry2D.is_polygon_clockwise(hull):
			hull.reverse()
		shape.add(hull)
	var length := path[-1].distance_to(path[0])
	if scale == 1.0 and length > 260.0:
		_dry_end(path[-1], (path[-1] - path[-2]).normalized(), shape)


func _dry_end(tip: Vector2, direction: Vector2, shape: Shape) -> void:
	var across := Vector2.RIGHT.rotated(BRUSH_ANGLE)
	for slot: float in [-0.27, 0.06, 0.31]:
		if _random.randf() < 0.3:
			continue
		var start := tip + across * BRUSH_WIDTH * (slot + _random.randf_range(-0.05, 0.05)) + direction * BRUSH_DEPTH * 1.6
		var back := start - direction * _random.randf_range(105.0, 190.0)
		var thick := across * _random.randf_range(3.5, 6.5)
		var wedge := PackedVector2Array([start - thick, start + thick, back])
		if Geometry2D.is_polygon_clockwise(wedge):
			wedge.reverse()
		shape.cut(wedge)


func _parse(text: String) -> Array[PackedVector2Array]:
	var paths: Array[PackedVector2Array] = []
	var numbers := PackedFloat32Array()
	var command := ""
	for token: String in text.split(" "):
		if not token[0].is_valid_int() and token[0] != "-":
			command = token[0]
			token = token.substr(1)
		numbers.append(token.to_float())
		if command == "M" and numbers.size() == 2:
			paths.append(PackedVector2Array([Vector2(numbers[0], numbers[1])]))
			numbers.clear()
		elif command == "L" and numbers.size() == 2:
			paths[-1].append(Vector2(numbers[0], numbers[1]))
			numbers.clear()
		elif command == "C" and numbers.size() == 6:
			var from := paths[-1][-1]
			for step: int in range(1, CURVE_STEPS + 1):
				paths[-1].append(from.bezier_interpolate(
					Vector2(numbers[0], numbers[1]), Vector2(numbers[2], numbers[3]), Vector2(numbers[4], numbers[5]),
					float(step) / CURVE_STEPS))
			numbers.clear()
	return paths


# --- TrueType container. Only the tables that Windows and FreeType require. ---

func _font_file(glyphs: Array[Glyph], codes: Dictionary[int, int]) -> PackedByteArray:
	var outlines := _writer()
	var offsets := _writer()
	var metrics := _writer()
	var limits := Rect2(Vector2.ZERO, Vector2.ONE)
	var most_points := 0
	var most_contours := 0
	var widest := 0
	for glyph: Glyph in glyphs:
		offsets.put_u32(outlines.get_size())
		metrics.put_u16(glyph.advance)
		widest = maxi(widest, glyph.advance)
		if glyph.contours.is_empty():
			metrics.put_16(0)
			continue
		var bounds := Rect2(glyph.contours[0][0], Vector2.ZERO)
		var total := 0
		for contour: PackedVector2Array in glyph.contours:
			total += contour.size()
			for point: Vector2 in contour:
				bounds = bounds.expand(point)
		limits = limits.merge(bounds)
		most_points = maxi(most_points, total)
		most_contours = maxi(most_contours, glyph.contours.size())
		metrics.put_16(int(bounds.position.x))
		_write_outline(glyph, bounds, outlines)
	offsets.put_u32(outlines.get_size())

	var head := _writer()
	for value: int in [0x00010000, 0x00010000, 0, 0x5F0F3CF5]:
		head.put_u32(value)
	head.put_u16(0x000B)
	head.put_u16(UNITS)
	for value: int in [0, 0, 0, 0]:
		head.put_u32(value)
	for value: float in [limits.position.x, limits.position.y, limits.end.x, limits.end.y]:
		head.put_16(int(value))
	for value: int in [0, 8, 2, 1, 0]:
		head.put_16(value)

	var hhea := _writer()
	hhea.put_u32(0x00010000)
	for value: int in [ASCENT, -DESCENT, 0, widest, 0, 0, int(limits.end.x), 1, 0, 0, 0, 0, 0, 0, 0, glyphs.size()]:
		hhea.put_16(value)

	var maxp := _writer()
	maxp.put_u32(0x00010000)
	for value: int in [glyphs.size(), most_points, most_contours, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0]:
		maxp.put_u16(value)

	var post := _writer()
	for value: int in [0x00030000, 0, 0, 0, 0, 0, 0, 0]:
		post.put_u32(value)

	return _container({
		"OS/2": _os2(codes, widest), "cmap": _cmap(codes), "glyf": outlines.data_array, "head": head.data_array,
		"hhea": hhea.data_array, "hmtx": metrics.data_array, "loca": offsets.data_array, "maxp": maxp.data_array,
		"name": _names(), "post": post.data_array,
	})


func _write_outline(glyph: Glyph, bounds: Rect2, out: StreamPeerBuffer) -> void:
	out.put_16(glyph.contours.size())
	for value: float in [bounds.position.x, bounds.position.y, bounds.end.x, bounds.end.y]:
		out.put_16(int(value))
	var last := -1
	for contour: PackedVector2Array in glyph.contours:
		last += contour.size()
		out.put_u16(last)
	out.put_u16(0)
	for index: int in last + 1:
		out.put_u8(1)
	for axis: int in 2:
		var previous := 0
		for contour: PackedVector2Array in glyph.contours:
			# TrueType fills clockwise contours, the opposite of Geometry2D.
			for index: int in range(contour.size() - 1, -1, -1):
				var value := int(contour[index][axis])
				out.put_16(value - previous)
				previous = value
	while out.get_size() % 4 != 0:
		out.put_u8(0)


func _cmap(codes: Dictionary[int, int]) -> PackedByteArray:
	var sorted := codes.keys()
	sorted.sort()
	var count := sorted.size() + 1
	var out := _writer()
	for value: int in [0, 1, 3, 1]:
		out.put_u16(value)
	out.put_u32(12)
	var power := 1
	var exponent := 0
	while power * 2 <= count:
		power *= 2
		exponent += 1
	for value: int in [4, 16 + count * 8, 0, count * 2, power * 2, exponent, (count - power) * 2]:
		out.put_u16(value)
	for code: int in sorted:
		out.put_u16(code)
	out.put_u16(0xFFFF)
	out.put_u16(0)
	for code: int in sorted:
		out.put_u16(code)
	out.put_u16(0xFFFF)
	for code: int in sorted:
		out.put_u16((codes[code] - code) & 0xFFFF)
	out.put_u16(1)
	for index: int in count:
		out.put_u16(0)
	return out.data_array


func _os2(codes: Dictionary[int, int], widest: int) -> PackedByteArray:
	var out := _writer()
	for value: int in [4, widest / 2, 700, 5, 0, 600, 600, 0, 100, 600, 600, 0, 300, 50, 300, 0]:
		out.put_16(value)
	for index: int in 10:
		out.put_u8(0)
	for index: int in 4:
		out.put_u32(3 if index == 0 else 0)
	out.put_data("SAJG".to_ascii_buffer())
	for value: int in [0x0020, codes.keys().min(), codes.keys().max(), ASCENT, -DESCENT, 0, ASCENT, DESCENT]:
		out.put_u16(value & 0xFFFF)
	out.put_u32(1)
	out.put_u32(0)
	for value: int in [500, 700, 0, 32, 1]:
		out.put_16(value)
	return out.data_array


func _names() -> PackedByteArray:
	var entries: Dictionary[int, String] = {
		0: "MIT, Colaboradores do projeto Santo Andre em jogo", 1: FAMILY, 2: "Regular", 3: FAMILY + " 1.0",
		4: FAMILY, 5: "Version 1.0", 6: "CartazSantoAndre-Regular",
	}
	var text := _writer()
	var out := _writer()
	for value: int in [0, entries.size(), 6 + entries.size() * 12]:
		out.put_u16(value)
	for id: int in entries:
		var start := text.get_size()
		for index: int in entries[id].length():
			text.put_u16(entries[id].unicode_at(index))
		for value: int in [3, 1, 0x0409, id, text.get_size() - start, start]:
			out.put_u16(value)
	return out.data_array + text.data_array


func _container(tables: Dictionary[String, PackedByteArray]) -> PackedByteArray:
	var out := _writer()
	out.put_u32(0x00010000)
	for value: int in [tables.size(), 128, 3, tables.size() * 16 - 128]:
		out.put_u16(value)
	var body := PackedByteArray()
	var start := 12 + tables.size() * 16
	for tag: String in tables:
		var data: PackedByteArray = tables[tag]
		var length := data.size()
		while data.size() % 4 != 0:
			data.append(0)
		out.put_data(tag.to_ascii_buffer())
		out.put_u32(_checksum(data))
		out.put_u32(start + body.size())
		out.put_u32(length)
		body.append_array(data)
	return out.data_array + body


func _checksum(data: PackedByteArray) -> int:
	var total := 0
	for index: int in range(0, data.size(), 4):
		total += (data[index] << 24) | (data[index + 1] << 16) | (data[index + 2] << 8) | data[index + 3]
	return total & 0xFFFFFFFF


func _writer() -> StreamPeerBuffer:
	var out := StreamPeerBuffer.new()
	out.big_endian = true
	return out
