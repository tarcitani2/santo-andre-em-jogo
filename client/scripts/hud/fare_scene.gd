class_name FareScene
extends Control
## The visit to a company, in a strip of comic torn in three: who pays on the left, the dice in
## the middle and who receives on the right. The number of the dice floods one side with tears and
## piles up money on the other, to the same height. It never takes the mouse; a click hurries it.

const SECONDS := 4.6
const OPEN_SECONDS := 0.24
const CLOSE_SECONDS := 0.22
const DICE_AT := 0.25
## When the sum is known and when everybody learns what it costs.
const SUM_AT := DICE_AT + DiceView.TUMBLE_SECONDS
const TOTAL_AT := SUM_AT + 0.45
const FULL_AT := TOTAL_AT + 1.1
const TOP := 0.15
const TALL := 0.7
## Where the two tears of the paper cross the strip, at the top and at the foot.
const LEFT_TEAR := Vector2(0.40, 0.34)
const RIGHT_TEAR := Vector2(0.66, 0.60)
const MOST_PIPS := 12.0
## Width of a person, in shares of the window.
const REACH := 0.41
const WATER := Color("4aa3d8")
const FOAM := Color("d9f1fb")
const BILL := Color("7fb58a")
const PAYS: Dictionary[String, Array] = {
	"rail": ["Paguei para ir em pé!", "E ainda atrasou!", "Cadê o meu bilhete único?!"],
	"cleaning": ["Limparam a minha carteira!", "Não sobrou nem o troco!", "Varreram o meu salário!"],
	"mall": ["Era só uma olhadinha!", "Cobraram até o estacionamento!", "Eu só vim no banheiro!"],
	"food": ["A esfirra mais cara da vida!", "E nem era de carne!", "Era para ser só um lanchinho!"],
}
const RECEIVES: Dictionary[String, Array] = {
	"rail": ["Próxima estação: meu bolso!", "Maiores intervalos, maiores lucros!", "Não segure as portas do cofre!"],
	"cleaning": ["Serviço de limpeza completo!", "Deixei brilhando!", "Aqui a gente limpa tudo!"],
	"mall": ["Volte sempre!", "Hoje tem promoção: para mim!", "Quer parcelar o choro?"],
	"food": ["Vai um limãozinho?", "Fecha a conta, chefe!", "Saiu quentinha a sua conta!"],
}


var _time := INF
var _dice: Array[int] = [1, 1]
var _each := ""
var _total := ""
var _company := ""
var _sector := ""
var _payer := 0
var _owner := 0
var _names: Array[String] = ["", ""]
var _lines: Array[String] = ["", ""]
var _strip := Control.new()
var _over := Control.new()
var _view := DiceView.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	_strip.clip_children = CLIP_CHILDREN_AND_DRAW
	var scene := Control.new()
	scene.name = "Scene"
	_strip.add_child(scene)
	add_child(_strip)
	add_child(_view)
	add_child(_over)
	for part: Control in [_strip, scene, _over]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
		part.set_anchors_preset(PRESET_FULL_RECT)
		part.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_strip.draw.connect(func() -> void: _strip.draw_colored_polygon(_outline(), Palette.INK))
	scene.draw.connect(_draw_sides.bind(scene))
	_over.draw.connect(_draw_words)
	hide()


func play(event: Dictionary, data: MatchData) -> void:
	_dice.assign((event["dice"] as Array).map(func(face: Variant) -> int: return int(face)))
	var property := int(event["property"])
	_sector = data.spaces()[data.space_of(property)]["sector"]
	_company = data.property_short(property)
	_each = GameClient.short_money(event["per_pip"])
	_total = GameClient.format_money(event["amount"]).trim_suffix(",00")
	_payer = data.character(int(event["player"]))
	_owner = data.character(int(event["owner"]))
	_names = [data.player_name(int(event["player"])), data.player_name(int(event["owner"]))]
	var salt := absi(str(event).hash())
	_lines = [PAYS[_sector][salt % PAYS[_sector].size()], RECEIVES[_sector][(salt / 7) % RECEIVES[_sector].size()]]
	_time = 0.0
	show()
	_redraw()


func clear() -> void:
	_time = INF
	hide()


func is_busy() -> bool:
	return _time != INF


## Straight to an instant, for the pictures of the tour.
func seek(time: float) -> void:
	_time = time
	_redraw()


func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if is_busy() and click != null and click.pressed and _time > TOTAL_AT:
		_time = maxf(_time, SECONDS - CLOSE_SECONDS)


func _process(delta: float) -> void:
	if not is_busy():
		return
	var before := _time
	_time += delta
	for cue: Array in [[DICE_AT, &"dice"], [SUM_AT, &"hit"], [TOTAL_AT + 0.35, &"cash"]]:
		if before < cue[0] and _time >= cue[0]:
			Sounds.play(cue[1])
			if cue[1] == &"dice":
				_view.roll(_dice[0], _dice[1])
	if _time >= SECONDS:
		clear()
		return
	_redraw()


func _redraw() -> void:
	queue_redraw()
	for part: CanvasItem in [_strip, _strip.get_child(0), _over]:
		part.queue_redraw()
	_view.visible = _time < SECONDS - CLOSE_SECONDS
	_view.scale = Vector2.ONE * size.y / 720.0
	_view.position = Vector2(size.x * 0.5, _room().position.y + _room().size.y * 0.36) - _view.size * _view.scale * Vector2(0.5, 0.5)


# --- Shapes ---

func _open() -> float:
	if Preferences.calm:
		return 1.0
	return minf(_ease(_share(0.0, OPEN_SECONDS)), 1.0 - _share(SECONDS - CLOSE_SECONDS, SECONDS))


func _room() -> Rect2:
	return Rect2(-20.0, size.y * TOP, size.x + 40.0, size.y * TALL)


func _outline(grow := 0.0) -> PackedVector2Array:
	var room := _room()
	var middle := room.get_center().y
	var tall := room.size.y * _open() / 2.0 + grow
	var slant := size.y * 0.035
	return [Vector2(room.position.x, middle - tall + slant), Vector2(room.end.x, middle - tall - slant), Vector2(room.end.x, middle + tall - slant), Vector2(room.position.x, middle + tall + slant)]


## One side of the strip, from the edge of the window to its tear.
func _side(is_payer: bool) -> PackedVector2Array:
	var top := size.y * (TOP - 0.06)
	var foot := size.y * (TOP + TALL + 0.06)
	if is_payer:
		return [Vector2(-20, top), Vector2(size.x * LEFT_TEAR.x, top), Vector2(size.x * LEFT_TEAR.y, foot), Vector2(-20, foot)]
	return [Vector2(size.x * RIGHT_TEAR.x, top), Vector2(size.x + 20, top), Vector2(size.x + 20, foot), Vector2(size.x * RIGHT_TEAR.y, foot)]


## How high the tears and the money go, from the foot of the strip.
func _level() -> float:
	var most := 0.1 + 0.72 * (_dice[0] + _dice[1]) / MOST_PIPS
	var share := _share(TOTAL_AT, FULL_AT)
	return most * (1.0 if Preferences.calm and share > 0.0 else _ease(share))


# --- Drawing ---

func _draw() -> void:
	if not is_busy():
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(Palette.INK, 0.55 * _open()))
	draw_colored_polygon(Kit.moved(_outline(10.0), Vector2(0, 9)), Color(Palette.INK, 0.7))
	draw_colored_polygon(_outline(10.0), Palette.INK)
	draw_colored_polygon(_outline(6.0), Kit.CREAM)


func _draw_sides(on: Control) -> void:
	if not is_busy() or size.x < 10.0:
		return
	_draw_person(on, true)
	_draw_person(on, false)
	# Over whoever is too large for the own side.
	var top := size.y * (TOP - 0.06)
	var foot := size.y * (TOP + TALL + 0.06)
	var middle: PackedVector2Array = [Vector2(size.x * LEFT_TEAR.x, top), Vector2(size.x * RIGHT_TEAR.x, top), Vector2(size.x * RIGHT_TEAR.y, foot), Vector2(size.x * LEFT_TEAR.y, foot)]
	on.draw_colored_polygon(middle, Palette.SLATE)
	Kit.halftone(on, middle, Palette.INK, PackedFloat32Array([0.5, 0.2, 0.5, 0.2]), 10.0)
	for tear: Vector2 in [LEFT_TEAR, RIGHT_TEAR]:
		var edge: PackedVector2Array = []
		for step: int in 13:
			var share := step / 12.0
			edge.append(Vector2(lerpf(tear.x, tear.y, share) * size.x + (7.0 if step % 2 == 0 else -7.0), size.y * lerpf(TOP - 0.06, TOP + TALL + 0.06, share)))
		on.draw_polyline(edge, Palette.INK, 15.0, true)
		on.draw_polyline(edge, Kit.CREAM, 7.0, true)


func _draw_person(on: Control, is_payer: bool) -> void:
	var who := _payer if is_payer else _owner
	var side := _side(is_payer)
	var ground := Cast.color(who).darkened(0.25) if is_payer else Cast.color(who)
	var area := Rect2(side[0], side[2] - side[0]) if is_payer else Rect2(side[3].x, side[0].y, side[1].x - side[3].x, side[2].y - side[0].y)
	Cutout.burst_in(on, side, area, ground)
	Kit.halftone(on, side, Palette.PAPER if not is_payer else Palette.INK, PackedFloat32Array([0.05, 0.3, 0.4, 0.1]), 9.0)
	var is_told := _time >= TOTAL_AT
	var pose := (&"loss" if is_told else &"wary") if is_payer else (&"laugh" if is_told else &"smug")
	var picture := Cast.face(who, pose, true)
	if not is_payer and is_told and picture == Cast.face(who, Cast.CALM, true):
		# Not everybody has a picture laughing.
		picture = Cast.face(who, &"smug", true)
	var room := _room()
	var wide := size.x * 0.36
	var enter := 0.0 if Preferences.calm else (1.0 - _ease(_share(0.05, 0.3))) * wide * (-1.0 if is_payer else 1.0)
	var center := size.x * (0.17 if is_payer else 0.83)
	var place := Cutout.place(picture, Rect2(center - wide / 2.0 + enter, room.position.y + room.size.y * 0.2, wide, room.size.y * 0.84))
	# Some pictures are cut straight at the sides. They grow until the tear and the window hide it.
	var zoom := clampf(size.x * REACH / place.size.x, 1.0, 1.3)
	place = Rect2(Vector2(place.get_center().x - place.size.x * zoom / 2.0, room.position.y + room.size.y * lerpf(0.2, 0.12, (zoom - 1.0) / 0.3)), place.size * zoom)
	if not is_payer and enter == 0.0:
		place.position.x = minf(place.position.x, size.x * (RIGHT_TEAR.y - 0.01))
	if not Preferences.calm and is_told:
		var beat := _time - TOTAL_AT
		place.position += Vector2(sin(beat * 46.0) * 3.0, 0.0) if is_payer else Vector2(0.0, -absf(sin(beat * 9.0)) * 13.0)
	if is_payer:
		on.draw_texture_rect(picture, place, false)
		_draw_tears(on, place, side)
		_draw_water(on, side)
	else:
		_draw_money(on, side, false)
		if is_told:
			_draw_rain(on, side)
		on.draw_texture_rect(picture, place, false)
		_draw_money(on, side, true)


## Two fountains, one from each side of the face, as in the old comics.
func _draw_tears(on: Control, place: Rect2, side: PackedVector2Array) -> void:
	if _time < TOTAL_AT:
		return
	var since := _time - TOTAL_AT
	var strong := 0.5 + 0.5 * (_dice[0] + _dice[1]) / MOST_PIPS
	var eyes := place.position + place.size * Vector2(0.5, 0.36)
	for way: float in [-1.0, 1.0]:
		var from := eyes + Vector2(way * place.size.x * 0.2, 0.0)
		for drop: int in 13:
			var age := fposmod(since * 1.5 + drop / 13.0, 1.0)
			if since * 1.5 < age:
				continue
			var at := from + Vector2(way * place.size.x * 0.42 * strong * age, place.size.y * (1.25 * age * age - 0.62 * strong * age))
			if not Geometry2D.is_point_in_polygon(at, side):
				continue
			var fat := lerpf(5.0, 12.0, age) * size.y / 720.0 * (0.7 + 0.5 * strong)
			on.draw_circle(at, fat + 3.0, Palette.INK, true, -1.0, true)
			on.draw_circle(at, fat, WATER, true, -1.0, true)
			on.draw_circle(at - Vector2(fat, fat) * 0.3, fat * 0.3, FOAM, true, -1.0, true)


## The tears fill the side up, with waves on top and bubbles under them.
func _draw_water(on: Control, side: PackedVector2Array) -> void:
	var level := _level()
	if level <= 0.0:
		return
	var room := _room()
	var top := room.end.y - room.size.y * level
	var surface: PackedVector2Array = []
	for step: int in 25:
		var x := lerpf(-24.0, size.x * 0.43, step / 24.0)
		var wave := 0.0 if Preferences.calm else sin(x * 0.026 + _time * 6.0) * 6.0 + sin(x * 0.011 - _time * 4.0) * 5.0
		surface.append(Vector2(x, top + wave))
	var body := surface.duplicate()
	body.append(Vector2(size.x * 0.43, room.end.y + 60.0))
	body.append(Vector2(-24.0, room.end.y + 60.0))
	for part: PackedVector2Array in Geometry2D.intersect_polygons(body, side):
		on.draw_colored_polygon(part, Color(WATER, 0.72))
	for part: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(surface, side):
		on.draw_polyline(part, Palette.INK, 9.0, true)
		on.draw_polyline(part, FOAM, 5.0, true)
	for bubble: int in 9:
		var rise := fposmod(_time * (0.35 + 0.06 * (bubble % 4)) + bubble * 0.37, 1.0)
		var at := Vector2(size.x * (0.03 + 0.034 * bubble) + sin(_time * 5.0 + bubble) * 5.0, lerpf(room.end.y, top + 16.0, rise))
		if at.y > top + 14.0:
			on.draw_arc(at, 4.0 + bubble % 3 * 2.5, 0.0, TAU, 14, FOAM, 2.5, true)


## Bundles of money, some behind the owner and some in front.
func _draw_money(on: Control, side: PackedVector2Array, is_front: bool) -> void:
	var level := _level()
	if level <= 0.0:
		return
	var room := _room()
	var bundle := Vector2(size.x * 0.074, size.y * 0.042)
	var rows := ceili(room.size.y * level * (0.42 if is_front else 1.0) / bundle.y)
	for row: int in rows:
		for column: int in 6:
			var seed_ := row * 7 + column * 3 + (1 if is_front else 0)
			var at := Vector2(size.x * 0.6 + column * bundle.x * 1.04 + (seed_ % 5 - 2) * 3.0, room.end.y - (row + 0.6) * bundle.y)
			if is_front and column in [2, 3] and row > 1:
				# The face stays in sight.
				continue
			var shape := Kit.box(Rect2(at, bundle))
			if Geometry2D.intersect_polygons(shape, side).is_empty():
				continue
			on.draw_colored_polygon(shape, BILL.darkened(0.12 * (seed_ % 3)))
			on.draw_rect(Rect2(at + Vector2(bundle.x * 0.4, 0), Vector2(bundle.x * 0.2, bundle.y)), Kit.CREAM)
			Kit.edge(on, shape, Palette.INK, 2.5)


## What the company sells falls behind whoever owns it.
func _draw_rain(on: Control, side: PackedVector2Array) -> void:
	if Preferences.calm:
		return
	var since := _time - TOTAL_AT
	var room := _room()
	for piece: int in 9:
		var fall := since * (0.5 + 0.09 * (piece % 4)) - 0.13 * (piece * 5 % 9)
		if fall < 0.0 or fall > 1.1:
			continue
		var at := Vector2(size.x * (0.68 + 0.036 * piece), lerpf(room.position.y - 40.0, room.end.y, fall))
		if Geometry2D.is_point_in_polygon(at, side):
			on.draw_set_transform(at, sin(since * 4.0 + piece) * 0.5)
			var plate := Rect2(-21, -21, 42, 42)
			Kit.plate(on, Kit.slab(plate, 8.0), Palette.CLOCK, 3.0, Vector2(3, 4))
			Icons.draw(on, _sector, plate.grow(-6.0), Palette.INK, 2.4)
			on.draw_set_transform(Vector2.ZERO)


func _draw_words() -> void:
	if not is_busy() or _open() < 0.9:
		return
	var room := _room()
	var zoom := size.y / 720.0
	_plate(_company, Vector2(size.x * 0.5, room.position.y + 4.0 * zoom), 27, Palette.CLOCK, Palette.INK, 0.3)
	for index: int in 2:
		_plate(_names[index], Vector2(size.x * (0.13 if index == 0 else 0.87), room.position.y + (12.0 if index == 0 else -14.0) * zoom), 21, Kit.CREAM, Palette.INK, 0.22)
	_fly_bills()
	if _time >= SUM_AT:
		_plate("%d × %s" % [_dice[0] + _dice[1], _each], Vector2(size.x * 0.5, room.position.y + room.size.y * 0.71), 30, Kit.CREAM, Palette.INK, 0.24, SUM_AT + 0.12)
	_plate(_total, Vector2(size.x * 0.49, room.position.y + room.size.y * 0.88), 44, Palette.STRIKE, Kit.CREAM, 0.3, TOTAL_AT)
	_say(_lines[0], Vector2(size.x * 0.2, room.end.y - 20.0 * zoom), Palette.TRANSIT, TOTAL_AT + 0.25)
	_say(_lines[1], Vector2(size.x * 0.81, room.end.y - 20.0 * zoom), Palette.CLOCK, TOTAL_AT + 0.75)


## From one side to the other, over everything.
func _fly_bills() -> void:
	if Preferences.calm or _time < TOTAL_AT:
		return
	var room := _room()
	for bill: int in 3 + _dice[0] + _dice[1]:
		var share := (_time - TOTAL_AT - 0.1 * bill) / 0.75
		if share <= 0.0 or share >= 1.0:
			continue
		var at := Vector2(lerpf(size.x * 0.24, size.x * 0.76, share), room.position.y + room.size.y * (0.62 - 0.34 * sin(share * PI)) + (bill % 3) * 16.0)
		_over.draw_set_transform(at, sin(share * 9.0 + bill) * 0.6)
		var paper := Kit.box(Rect2(-27, -14, 54, 28))
		_over.draw_colored_polygon(paper, BILL)
		_over.draw_circle(Vector2.ZERO, 8.0, Kit.CREAM, true, -1.0, true)
		Kit.edge(_over, paper, Palette.INK, 3.0)
		_over.draw_set_transform(Vector2.ZERO)


## Words on a slab, which lands at `from`.
func _plate(text: String, center: Vector2, letters: int, ground: Color, ink: Color, room := 0.4, from := 0.0) -> void:
	if _time < from:
		return
	var zoom := size.y / 720.0
	var fitted := Kit.fit(Kit.UPRIGHT, text.to_upper(), int(letters * zoom), size.x * room - 40.0)
	var side := Vector2(Kit.wide(Kit.UPRIGHT, text.to_upper(), fitted) + 44.0 * zoom, letters * 1.55 * zoom)
	var grow := 1.0 if Preferences.calm or from == 0.0 else lerpf(1.7, 1.0, _ease(_share(from, from + 0.16)))
	_over.draw_set_transform(center, -0.025, Vector2.ONE * grow)
	Kit.plate(_over, Kit.slab(Rect2(-side / 2.0, side), 11.0), ground, 3.5, Vector2(5, 6))
	_over.draw_string(Kit.UPRIGHT, Vector2(-side.x / 2.0, fitted * 0.36), text.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, side.x, fitted, ink)
	_over.draw_set_transform(Vector2.ZERO)


func _say(text: String, center: Vector2, ground: Color, from: float) -> void:
	_plate(text, center, 23, ground, Palette.INK, 0.36, from)


func _share(from: float, to: float) -> float:
	return clampf((_time - from) / (to - from), 0.0, 1.0)


func _ease(share: float) -> float:
	return 1.0 - pow(1.0 - share, 3.0)
