extends SceneTree
## Draws "Trilho", the display lettering of the game, and writes client/fonts/trilho.ttf,
## the icon of the game and the icon of the installer.
## Every letter is a skeleton swept by one leaning slab, so all of them end in the same cut.
## Run: .\dev.cmd art

const OUTPUT := "res://fonts/trilho.ttf"
const ICON := "res://icon.svg"
const WINDOWS_ICON := "res://icon.ico"
const ICON_SIZES: Array[int] = [256, 64, 48, 32, 16]
const FAMILY := "Trilho Santo Andre"
const UNITS := 1000
const ASCENT := 960
const DESCENT := 240
const BASELINE_LIFT := 70.0
## The slab: its top and bottom edges lean like the three bars of the brand.
const STEM := 144.0
const BAR := 116.0
const LEAN := 26.0
const CURVE_STEPS := 10
const SIDE_BEARING := 20.0
const DIGITS := "0123456789"
const DIGIT_ADVANCE := 420

## Skeletons in a box CAP units high. M moves, L draws a line, C draws a curve.
const SKELETONS: Dictionary[String, String] = {
	"A": "M0 0 L112 620 L156 620 L268 0 M66 125 L202 125",
	"B": "M0 0 L0 620 L105 620 C190 620 222 580 222 485 C222 385 185 330 100 330 L0 330 M100 330 C200 330 236 270 236 165 C236 50 200 0 105 0 L0 0",
	"C": "M236 400 L236 470 C236 562 206 620 118 620 C30 620 0 562 0 470 L0 150 C0 58 30 0 118 0 C206 0 236 58 236 150 L236 215",
	"D": "M0 0 L0 620 L95 620 C200 620 236 565 236 465 L236 155 C236 55 200 0 95 0 L0 0",
	"E": "M200 620 L0 620 L0 0 L205 0 M0 318 L175 318",
	"F": "M200 620 L0 620 L0 0 M0 300 L170 300",
	"G": "M236 420 L236 470 C236 562 206 620 118 620 C30 620 0 562 0 470 L0 150 C0 58 30 0 118 0 C206 0 236 58 236 150 L236 285 L140 285",
	"H": "M0 0 L0 620 M236 0 L236 620 M0 315 L236 315",
	"I": "M0 0 L0 620",
	"J": "M200 620 L200 150 C200 50 170 0 95 0 C25 0 0 45 0 130 L0 185",
	"K": "M0 0 L0 620 M225 620 L40 300 M75 360 L240 0",
	"L": "M0 620 L0 0 L190 0",
	"M": "M0 0 L0 620 L40 620 L200 190 L360 620 L400 620 L400 0",
	"N": "M0 0 L0 620 L40 620 L215 0 L255 0 L255 620",
	"O": "M118 620 C30 620 0 562 0 470 L0 150 C0 58 30 0 118 0 C206 0 236 58 236 150 L236 470 C236 562 206 620 118 620",
	"P": "M0 0 L0 620 L105 620 C205 620 236 575 236 460 C236 335 200 275 105 275 L0 275",
	"Q": "M118 620 C30 620 0 562 0 470 L0 150 C0 58 30 0 118 0 C206 0 236 58 236 150 L236 470 C236 562 206 620 118 620 M140 130 L262 -60",
	"R": "M0 0 L0 620 L105 620 C200 620 232 575 232 470 C232 365 195 310 105 310 L0 310 M120 310 L238 0",
	"S": "M228 440 L228 480 C228 570 195 620 115 620 C32 620 0 570 0 480 C0 390 45 350 115 315 C190 278 236 240 236 145 C236 52 200 0 118 0 C32 0 0 52 0 150 L0 190",
	"T": "M0 620 L250 620 M125 620 L125 0",
	"U": "M0 620 L0 150 C0 50 35 0 118 0 C200 0 236 50 236 150 L236 620",
	"V": "M0 620 L105 0 L145 0 L250 620",
	"W": "M0 620 L85 0 L122 0 L226 440 L246 440 L350 0 L387 0 L472 620",
	"X": "M0 620 L235 0 M235 620 L0 0",
	"Y": "M0 620 L122 290 L245 620 M122 290 L122 0",
	"Z": "M0 620 L215 620 L0 0 L220 0",
	"0": "M118 620 C30 620 0 562 0 470 L0 150 C0 58 30 0 118 0 C206 0 236 58 236 150 L236 470 C236 562 206 620 118 620",
	"1": "M0 470 L105 620 L112 620 L112 0",
	"2": "M0 440 L0 480 C0 570 35 620 115 620 C200 620 232 570 232 475 C232 390 195 330 140 250 L0 40 L0 0 L232 0",
	"3": "M0 470 L0 490 C0 575 35 620 115 620 C195 620 230 575 230 480 C230 380 195 330 105 330 C200 330 236 275 236 165 C236 55 200 0 118 0 C32 0 0 50 0 145 L0 165",
	"4": "M175 0 L175 620 L150 620 L0 190 L0 150 L250 150",
	"5": "M215 620 L15 620 L5 345 C40 380 75 390 115 390 C200 390 236 330 236 200 C236 60 200 0 118 0 C32 0 0 50 0 140",
	"6": "M228 470 L228 480 C228 575 195 620 118 620 C30 620 0 562 0 465 L0 155 C0 55 32 0 118 0 C204 0 236 55 236 180 C236 305 200 360 120 360 C60 360 20 330 0 290",
	"7": "M0 620 L232 620 L95 0",
	"8": "M118 325 C40 325 8 375 8 470 C8 570 40 620 118 620 C196 620 228 570 228 470 C228 375 196 325 118 325 C32 325 0 265 0 165 C0 55 35 0 118 0 C201 0 236 55 236 165 C236 265 204 325 118 325",
	"9": "M8 150 L8 140 C8 45 41 0 118 0 C206 0 236 58 236 155 L236 465 C236 565 204 620 118 620 C32 620 0 565 0 440 C0 315 36 260 116 260 C176 260 216 290 236 330",
	".": "M0 0 L1 0",
	",": "M12 10 L0 -85",
	":": "M0 0 L1 0 M0 350 L1 350",
	";": "M12 10 L0 -85 M10 350 L11 350",
	"!": "M0 620 L4 235 M4 0 L5 0",
	"?": "M0 455 L0 480 C0 575 35 620 115 620 C200 620 232 570 232 475 C232 380 118 345 118 235 L118 220 M118 0 L119 0",
	"-": "M0 275 L95 275",
	"+": "M0 280 L230 280 M115 420 L115 140",
	"/": "M0 -20 L190 640",
	"=": "M0 385 L210 385 M0 185 L210 185",
	"(": "M95 690 C0 540 0 80 95 -70",
	")": "M0 690 C95 540 95 80 0 -70",
	"%": "M70 620 C15 620 0 580 0 500 C0 420 15 380 70 380 C125 380 140 420 140 500 C140 580 125 620 70 620 M360 620 L90 0 M380 240 C325 240 310 200 310 120 C310 40 325 0 380 0 C435 0 450 40 450 120 C450 200 435 240 380 240",
	"$": "M228 440 L228 470 C228 545 195 590 115 590 C32 590 0 545 0 470 C0 390 45 350 115 315 C190 278 236 240 236 155 C236 75 200 30 118 30 C32 30 0 75 0 160 L0 185 M116 720 L116 -100",
	"&": "M300 260 C290 90 220 0 120 0 C35 0 0 60 0 150 C0 260 60 310 120 360 C170 400 195 430 195 500 C195 585 165 620 115 620 C60 620 35 580 35 510 C35 420 90 340 300 0",
	"\"": "M0 620 L0 470 M165 620 L165 470",
	"'": "M0 620 L0 470",
	"ª": "M0 330 L60 620 L85 620 L145 330 M25 420 L120 420",
	"º": "M70 620 C15 620 0 580 0 480 C0 380 15 340 70 340 C125 340 140 380 140 480 C140 580 125 620 70 620",
}
const MARKS: Dictionary[String, String] = {
	"acute": "M-20 775 L70 850", "grave": "M-70 850 L20 775", "circumflex": "M-95 775 L0 850 L95 775",
	"tilde": "M-120 790 L-55 835 L45 790 L120 835", "diaeresis": "M-80 805 L-79 805 M80 805 L81 805",
	"cedilla": "M5 -60 L30 -105 L-35 -170",
}
const ACCENTED: Dictionary[String, Array] = {
	"Á": ["A", "acute"], "À": ["A", "grave"], "Â": ["A", "circumflex"], "Ã": ["A", "tilde"],
	"É": ["E", "acute"], "Ê": ["E", "circumflex"], "Í": ["I", "acute"], "Ó": ["O", "acute"],
	"Ô": ["O", "circumflex"], "Õ": ["O", "tilde"], "Ú": ["U", "acute"], "Ü": ["U", "diaeresis"], "Ç": ["C", "cedilla"],
}
const MARK_SCALE := 0.58


class Glyph:
	var advance: int = 0
	var contours: Array[PackedVector2Array] = []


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


## The initials over the three bars, on ink.
func _write_icons(first: Glyph, second: Glyph) -> void:
	var letters := ""
	var left := 0
	for glyph: Glyph in [first, second]:
		for contour: PackedVector2Array in glyph.contours:
			for index: int in contour.size():
				letters += "%s%d %d" % ["M" if index == 0 else "L", left + int(contour[index].x), -int(contour[index].y)]
			letters += "Z"
		left += glyph.advance
	var drawing := """<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">
<path d="M8 20L248 8V236L8 248Z" fill="#141625"/>
<path d="M34 247L78 17H116L72 245ZM98 244L142 14H180L136 242ZM162 241L206 11H244L200 239Z" fill="#ff493b"/>
<path transform="translate(33 199) scale(%.4f) skewX(-8)" fill="#141625" stroke="#141625" stroke-width="86" stroke-linejoin="round" d="%s"/>
<path transform="translate(33 199) scale(%.4f) skewX(-8)" fill="#ffd34d" fill-rule="evenodd" d="%s"/>
</svg>
""" % [176.0 / left, letters, 176.0 / left, letters]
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
	# Digits share one width, so a running clock never shakes.
	if DIGITS.contains(letter):
		var shift := Vector2(floorf((DIGIT_ADVANCE - glyph.advance) / 2.0), 0.0)
		for index: int in glyph.contours.size():
			glyph.contours[index] = Transform2D(0.0, shift) * glyph.contours[index]
		glyph.advance = DIGIT_ADVANCE
	codes[letter.unicode_at(0)] = glyphs.size()
	codes[letter.to_lower().unicode_at(0)] = glyphs.size()
	glyphs.append(glyph)


func _space() -> Glyph:
	var glyph := Glyph.new()
	glyph.advance = 190
	return glyph


func _missing() -> Glyph:
	var glyph := Glyph.new()
	glyph.advance = 420
	glyph.contours = [PackedVector2Array([Vector2(60, 0), Vector2(60, 700), Vector2(360, 700), Vector2(360, 0)])]
	return glyph


func _draw_letter(base: String, mark: String) -> Glyph:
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
	for contour: PackedVector2Array in shape.outers + shape.holes:
		var points := PackedVector2Array()
		for point: Vector2 in contour:
			var placed := Vector2(point.x - left + SIDE_BEARING, point.y + BASELINE_LIFT)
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


	## Clipping returns filled polygons, so holes need their direction back.
	func _without(regions: Array[PackedVector2Array], piece: PackedVector2Array) -> Array[PackedVector2Array]:
		var left: Array[PackedVector2Array] = []
		for region: PackedVector2Array in regions:
			for item: PackedVector2Array in Geometry2D.clip_polygons(region, piece):
				if not Geometry2D.is_polygon_clockwise(item):
					item.reverse()
				left.append(item)
		return left


func _slab(scale: float) -> PackedVector2Array:
	var half := Vector2(STEM, BAR) * scale / 2.0
	var lean := LEAN * scale / 2.0
	return PackedVector2Array([
		Vector2(-half.x, -half.y - lean), Vector2(half.x, -half.y + lean), Vector2(half.x, half.y + lean), Vector2(-half.x, half.y - lean)])


func _sweep(path: PackedVector2Array, scale: float, shape: Shape) -> void:
	var slab := _slab(scale)
	for index: int in path.size() - 1:
		var points := PackedVector2Array()
		for corner: Vector2 in slab:
			points.append(corner + path[index])
			points.append(corner + path[index + 1])
		var hull := Geometry2D.convex_hull(points)
		hull.remove_at(hull.size() - 1)
		if Geometry2D.is_polygon_clockwise(hull):
			hull.reverse()
		shape.add(hull)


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
		4: FAMILY, 5: "Version 1.0", 6: "TrilhoSantoAndre-Regular",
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
