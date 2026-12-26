class_name TrainTitles
extends SecretAct
## What is written over the Christmas train: the bars of a film, the noises as in a comic, the
## driver shouting and the name of the show stamped at the end. The board is under it.

const NAMES := ["TREM DE", "NATAL"]
const HINT := "Passou por cima, pegou!"
const NIGHT := Color("0a0e26")
const SHOUT_FROM := 16.3
const SHOUT_TO := 19.7

## The other way round: a short goodbye, with who got the panettone.
var is_leaving := false
var farewell := ""

var _tonho := maxi(Cast.PEOPLE.find_custom(func(person: Dictionary) -> bool: return person["slug"] == "tonho"), 0)


func _draw() -> void:
	if is_leaving:
		_draw_farewell()
		return
	if Preferences.calm:
		if beat >= TrainShow.FINALE:
			_draw_name()
		return
	_draw_vignette()
	_draw_rush()
	_draw_noises()
	_draw_driver()
	_draw_bars()
	_draw_crossing()
	if beat >= TrainShow.FINALE:
		_draw_name()


## Dark corners while the lights are off, so that the eye goes to the lamp.
func _draw_vignette() -> void:
	var dark := smoothstep(2.0, 5.0, beat) * (1.0 - share(TrainShow.LIFT, TrainShow.GONE))
	if dark <= 0.0 or beat >= TrainShow.FINALE:
		return
	var reach := size.length() * 0.5
	for ring: int in 10:
		var near := lerpf(0.72, 1.12, ring / 9.0)
		draw_arc(size / 2.0, reach * near, 0.0, TAU, 72, Color(NIGHT, 0.075 * dark * (ring + 1) / 5.0), reach * 0.09)


## Two slanted bars, as in a film.
func _draw_bars() -> void:
	var in_ := land(share(4.0, 5.2)) * (1.0 - share(27.2, 27.6))
	if in_ <= 0.01 or beat >= TrainShow.FINALE:
		return
	var tall := size.y * 0.095 * in_
	var lean := size.y * 0.02 * in_
	draw_colored_polygon(PackedVector2Array([Vector2(-4, -4), Vector2(size.x + 4, -4), Vector2(size.x + 4, tall - lean), Vector2(-4, tall + lean)]), Palette.INK)
	draw_colored_polygon(PackedVector2Array([Vector2(-4, size.y + 4), Vector2(size.x + 4, size.y + 4), Vector2(size.x + 4, size.y - tall - lean), Vector2(-4, size.y - tall + lean)]), Palette.INK)
	for edge: PackedVector2Array in [
		PackedVector2Array([Vector2(-4, tall + lean), Vector2(size.x + 4, tall - lean)]), PackedVector2Array([Vector2(-4, size.y - tall + lean), Vector2(size.x + 4, size.y - tall - lean)])]:
		draw_polyline(edge, Palette.CLOCK, 4.0 * unit(), true)


## Lines from the border to the middle, for as long as it runs behind us or at us.
func _draw_rush() -> void:
	var force := 0.0
	if beat >= TrainShow.START and beat < 12.0:
		force = 0.5 + 0.5 * exp(-(beat - TrainShow.START))
	elif beat >= 16.0 and beat < 20.0:
		force = 0.55
	elif beat >= 25.0 and beat < TrainShow.FINALE:
		force = share(25.0, 27.0) * 1.3
	if force <= 0.0:
		return
	var middle := size / 2.0
	var far := size.length() * 0.62
	var picture := int(beat * 8.0)
	for line: int in 34:
		var angle := TAU * (line + fposmod(sin(line * 12.9 + picture * 4.1) * 437.5, 1.0)) / 34.0
		var inner := far * lerpf(0.78, 0.55, fposmod(sin(line * 7.7 + picture * 2.3) * 911.0, 1.0) * force)
		var thick := 0.004 + 0.011 * fposmod(sin(line * 3.3 + picture) * 77.0, 1.0)
		draw_colored_polygon(PackedVector2Array([middle + Vector2.from_angle(angle) * inner, middle + Vector2.from_angle(angle + thick) * far, middle + Vector2.from_angle(angle - thick) * far]),
			Color(Kit.CREAM, 0.34 * force))


func _draw_noises() -> void:
	_noise("CLACK!", 3.0, 3.9, Vector2(0.5, 0.5), 80, -0.06, Kit.CREAM, Palette.INK)
	_noise("FÓÓÓM!", 6.8, 8.0, Vector2(0.3, 0.3), 118, -0.12, Palette.CLOCK, Palette.STRIKE)
	_noise("DIN-DÓN!", 12.25, 13.4, Vector2(0.67, 0.27), 92, 0.07, Kit.CREAM, StreetPlate.BLUE)
	if beat >= 13.0 and beat < 15.8:
		_ribbon("Próxima estação: Natal. Cuidado com o vão!", Vector2(size.x * 0.5, size.y * 0.2), 31, land(share(13.0, 13.4)) * (1.0 - share(15.5, 15.8)))
	_noise("VRUUUM!", 24.2, 26.4, Vector2(0.27, 0.32), 122, -0.1, Palette.CLOCK, Palette.STRIKE)


func _noise(text: String, from: float, to: float, at: Vector2, letters: float, lean: float, face: Color, side: Color) -> void:
	if beat < from or beat >= to:
		return
	var grow := land(share(from, from + 0.35)) * (1.0 - share(to - 0.2, to))
	if grow <= 0.02:
		return
	var place := at * size + tremble(since(from), 9.0 * unit()) + Vector2(sin(beat * 47.0), cos(beat * 41.0)) * 1.6 * unit()
	shout(self, text, place, letters * unit(), lean, grow * (1.0 + 0.05 * (beat - from)), face, side, 0.09)


## Seu Tonho has no brakes, and says so.
func _draw_driver() -> void:
	if beat < SHOUT_FROM or beat >= SHOUT_TO:
		return
	var in_ := land(share(SHOUT_FROM, SHOUT_FROM + 0.45)) * (1.0 - share(SHOUT_TO - 0.3, SHOUT_TO))
	var tall := size.y * 0.5
	var wide := tall * 0.86
	var left := lerpf(-wide * 1.3, size.x * 0.035, in_)
	var top := size.y * 0.46
	var panel := PackedVector2Array([Vector2(left + 26 * unit(), top), Vector2(left + wide, top + 14 * unit()), Vector2(left + wide - 30 * unit(), top + tall * 0.86), Vector2(left, top + tall * 0.82)])
	draw_colored_polygon(Transform2D(0.0, Vector2(9, 11) * unit()) * panel, Palette.INK)
	draw_colored_polygon(panel, Cast.color(_tonho))
	Kit.halftone(self, panel, Palette.INK, PackedFloat32Array([0.0, 0.1, 0.42, 0.34]), 8.0 * unit())
	var picture := Cast.face(_tonho, &"shock", true)
	var room := Rect2(Vector2(left + wide * 0.05, top - tall * 0.1), Vector2(wide * 0.86, tall * 0.93))
	var place := Cutout.place(picture, room, false, Cast.face_room(_tonho, &"shock"))
	Cutout.draw(self, picture, place, null, Color.WHITE, Vector2(0.16, 0.2))
	Kit.edge(self, panel, Palette.INK, 6.0 * unit())
	# The balloon.
	var words := ["SEGURA QUE O", "FREIO CONGELOU!"]
	var letters := int(33 * unit())
	var long := 0.0
	for line: String in words:
		long = maxf(long, Kit.wide(Kit.LETTERS, line, letters))
	var from := Vector2(left + wide * 0.9, top + tall * 0.2)
	var box := Rect2(from + Vector2(24, 0) * unit(), Vector2(long + 52 * unit(), letters * 2.7))
	var grow := land(share(SHOUT_FROM + 0.3, SHOUT_FROM + 0.7)) * (1.0 - share(SHOUT_TO - 0.3, SHOUT_TO))
	if grow <= 0.02:
		return
	draw_set_transform(from, -0.03, Vector2.ONE * grow)
	var balloon := Transform2D(0.0, -from) * PackedVector2Array([box.position + Vector2(8, 0), Vector2(box.end.x, box.position.y - 6), Vector2(box.end.x + 8, box.end.y), Vector2(box.position.x + 30, box.end.y + 6),
		Vector2(box.position.x - 26, box.end.y + 22), Vector2(box.position.x, box.end.y - 14)])
	draw_colored_polygon(Transform2D(0.0, Vector2(6, 7) * unit()) * balloon, Palette.INK)
	draw_colored_polygon(balloon, Kit.CREAM)
	Kit.edge(self, balloon, Palette.INK, 4.0 * unit())
	for line: int in words.size():
		draw_string(Kit.LETTERS, Vector2(24 * unit(), letters * (1.05 + line * 1.12)), words[line], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, letters, Palette.STRIKE if line == 1 else Palette.INK)
	draw_set_transform(Vector2.ZERO)


## It goes through whoever is watching: the lamp fills the screen, a blink of nothing and then the
## light. One single flash.
func _draw_crossing() -> void:
	if beat >= 27.0 and beat < TrainShow.FINALE:
		var full := share(27.0, 27.38)
		var color := Color("fff1c0").lerp(Palette.INK, share(27.42, 27.56))
		draw_circle(size / 2.0, size.length() * 0.62 * full * full, color)
	elif beat >= TrainShow.FINALE and beat < 28.7:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Kit.CREAM, 0.9 * (1.0 - share(28.0, 28.7))))


## The name falls in two blows, over a star of torn paper.
func _draw_name() -> void:
	var out := 1.0 - share(31.4, TrainShow.LENGTH)
	var at := Vector2(size.x * 0.5, size.y * 0.45) + tremble(since(28.0), 16.0 * unit()) + tremble(since(28.5), 13.0 * unit())
	at.y -= (1.0 - out) * size.y * 0.75
	var first := 1.0 if Preferences.calm else land(share(28.0, 28.35))
	var second := 1.0 if Preferences.calm else land(share(28.5, 28.85))
	star(self, at, 292.0 * unit() * first, 15, beat * 0.05, Palette.INK)
	star(self, at, 276.0 * unit() * first, 15, beat * 0.05, Palette.STRIKE)
	star(self, at, 222.0 * unit() * first, 15, beat * 0.05 + 0.2, Color("2f8f5b"))
	if first > 0.02:
		shout(self, NAMES[0], at + Vector2(-16, -68) * unit(), 88.0 * unit(), -0.05, first, Kit.CREAM, StreetPlate.BLUE, 0.08)
	if beat >= 28.5 and second > 0.02:
		shout(self, NAMES[1], at + Vector2(8, 42) * unit(), 156.0 * unit(), -0.05, second, Palette.CLOCK, Palette.STRIKE, 0.09)
	var told := 1.0 if Preferences.calm else land(share(29.2, 29.6))
	if beat >= 29.2 and told > 0.02:
		_ribbon(HINT, at + Vector2(0, 156) * unit(), 32, told)


func _ribbon(text: String, at: Vector2, letters: int, grow: float) -> void:
	var tall := int(letters * unit())
	var wide := Kit.wide(Kit.UPRIGHT, text.to_upper(), tall) + 56.0 * unit()
	draw_set_transform(at, -0.03, Vector2(grow, 1.0))
	var slab := Kit.slab(Rect2(-wide / 2.0, -tall * 0.85, wide, tall * 1.6), 12.0 * unit())
	Kit.plate(self, slab, Kit.CREAM, 4.0 * unit(), Vector2(6, 7) * unit())
	draw_string(Kit.UPRIGHT, Vector2(-wide / 2.0, tall * 0.33), text.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, wide, tall, Palette.INK)
	draw_set_transform(Vector2.ZERO)


func _draw_farewell() -> void:
	var grow := (1.0 if Preferences.calm else land(share(1.0, 1.5))) * (1.0 - share(TrainShow.BACK_LENGTH - 0.8, TrainShow.BACK_LENGTH))
	if beat < 1.0 or grow <= 0.02:
		return
	var at := Vector2(size.x * 0.5, size.y * 0.4)
	shout(self, "TCHAU, TREM!", at, 104.0 * unit(), -0.05, grow, Palette.CLOCK, Palette.STRIKE, 0.09)
	if beat >= 3.0 and not farewell.is_empty():
		_ribbon(farewell, at + Vector2(0, 104) * unit(), 25, minf(grow, land(share(3.0, 3.5))))
