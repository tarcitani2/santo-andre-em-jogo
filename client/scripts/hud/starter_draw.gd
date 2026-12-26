class_name StarterDraw
extends Control
## Who starts the match, drawn before everybody: a light runs over the faces of the table, slows down
## and stops. The server had already chosen, by chance, before anybody saw it. This only tells it.
## A click or a key goes straight to the end.

signal landed
signal done

const TITLE := "Quem começa?"
const SIDE := Vector2(122, 158)
const GAP := 14.0
const PAD := 11.0
## Times that the light goes around before the last one, and how long it runs.
const LAPS := 3
const FEWEST_HOPS := 14
const RUN_SECONDS := 3.4
const SHOWN_SECONDS := 1.9
const FADE_SECONDS := 0.25
const GROW := 0.22
const WORD := 64
const TITLE_SCALE := 0.9

## Says whether something still covers the screen. Nothing moves until it leaves.
var is_covered := func() -> bool: return false

var _names: Array[String] = []
var _colors: Array[Color] = []
var _faces: Array[Portrait] = []
var _starter := 0
var _is_mine := false
var _hops := 0
var _time := 0.0
var _lit := 0
var _landed_at := -1.0
var _title: Banner


## `starter` is the place of whoever begins, in the order of the table.
static func create(data: MatchData) -> StarterDraw:
	var draw := StarterDraw.new()
	for player: Dictionary in data.view["players"]:
		var id := int(player["id"])
		if id == data.turn():
			draw._starter = draw._names.size()
		draw._names.append("Você" if id == data.me else data.player_name(id))
		draw._colors.append(data.player_color(id))
		var face := Portrait.create(data.character(id), Vector2.ONE * (SIDE.x - PAD * 2.0))
		draw._faces.append(face)
		draw.add_child(face)
	draw._is_mine = data.is_my_turn()
	var count := draw._names.size()
	# The light starts on the first card and stops on the right one.
	draw._hops = LAPS * count + draw._starter
	while draw._hops < FEWEST_HOPS:
		draw._hops += count
	return draw


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_title = Banner.create(TITLE, &"clapper")
	_title.scale = Vector2.ONE * TITLE_SCALE
	add_child(_title)
	resized.connect(_place)


func _ready() -> void:
	if Preferences.calm:
		_time = RUN_SECONDS
	_place()


func starter_name() -> String:
	return _names[_starter]


func has_landed() -> bool:
	return _landed_at >= 0.0


func _process(delta: float) -> void:
	if not has_landed() and is_covered.call():
		return
	_time += minf(delta, 0.1)
	if not has_landed():
		var at := _light_at(_time)
		if at != _lit:
			_lit = at
			Sounds.play(&"tick", 0.9 + 0.35 * _progress(_time))
		if _time >= RUN_SECONDS:
			_land()
	else:
		var since := _time - _landed_at
		modulate.a = clampf((SHOWN_SECONDS + FADE_SECONDS - since) / FADE_SECONDS, 0.0, 1.0)
		if since >= SHOWN_SECONDS + FADE_SECONDS:
			done.emit()
			queue_free()
	_place()
	queue_redraw()


func _land() -> void:
	_landed_at = _time
	_lit = _starter
	_faces[_starter].pose = &"cheer"
	Sounds.play(&"hit")
	if _is_mine:
		Sounds.play(&"turn")
	landed.emit()


## Fast at first and slower and slower until it stops.
func _progress(time: float) -> float:
	return 1.0 - pow(1.0 - clampf(time / RUN_SECONDS, 0.0, 1.0), 2.6)


func _light_at(time: float) -> int:
	return floori(_progress(time) * _hops + 0.001) % _names.size()


func _input(event: InputEvent) -> void:
	var is_press := event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventMouseButton)
	if not is_press or is_covered.call():
		return
	get_viewport().set_input_as_handled()
	if has_landed():
		_time = _landed_at + SHOWN_SECONDS
	else:
		_time = RUN_SECONDS


# --- Shape ---

func _since_landing() -> float:
	return _time - _landed_at if has_landed() else 0.0


func _card(index: int) -> Rect2:
	var count := _names.size()
	var wide := count * SIDE.x + (count - 1) * GAP
	var corner := Vector2((size.x - wide) / 2.0 + index * (SIDE.x + GAP), size.y * 0.5 - SIDE.y * 0.5 - 10.0)
	var area := Rect2(corner, SIDE)
	if index == _lit:
		area.position.y -= 10.0
	return area


## The one that was drawn comes forward with a jump.
func _growth(index: int) -> float:
	if index != _starter or not has_landed():
		return 1.0
	var since := _since_landing()
	return 1.0 + GROW * (1.0 - exp(-since * 14.0) * cos(since * 22.0))


func _place() -> void:
	_title.position = Vector2((size.x - _title.size.x * TITLE_SCALE) / 2.0, _card(0).position.y - 190.0 if size.y > 0.0 else 0.0)
	for index: int in _faces.size():
		var card := _card(index)
		var grow := _growth(index)
		var face := _faces[index]
		face.scale = Vector2.ONE * grow
		face.size = Vector2.ONE * (SIDE.x - PAD * 2.0)
		face.position = card.get_center() + (card.position + Vector2(PAD, PAD) - card.get_center()) * grow
		face.modulate = Color(0.42, 0.4, 0.42) if has_landed() and index != _starter else Color.WHITE


func _draw() -> void:
	# Nearly closed, or the table behind would tell who starts before the light stops.
	draw_rect(Rect2(Vector2.ZERO, size), Color(Palette.INK, 0.97))
	if has_landed():
		_draw_rays()
	for index: int in _names.size():
		if index != _starter:
			_draw_card(index)
	_draw_card(_starter)
	if has_landed():
		_draw_word()


## The colour of whoever starts opens behind the cards.
func _draw_rays() -> void:
	var middle := _card(_starter).get_center()
	var reach := size.length() * minf(1.0, _since_landing() * 5.0)
	var turn := 0.0 if Preferences.calm else _since_landing() * 0.12
	for ray: int in 18:
		var angle := TAU * ray / 18.0 + turn
		draw_colored_polygon(PackedVector2Array([middle, middle + Vector2.from_angle(angle) * reach, middle + Vector2.from_angle(angle + TAU / 36.0) * reach]), Color(_colors[_starter], 0.5))


func _draw_card(index: int) -> void:
	var card := _card(index)
	var grow := _growth(index)
	draw_set_transform(card.get_center(), 0.0, Vector2.ONE * grow)
	var area := Rect2(-card.size / 2.0, card.size)
	var is_out := has_landed() and index != _starter
	var ground := Palette.CLOCK if index == _lit else (Color("7d735f") if is_out else Kit.CREAM)
	if index == _lit and not is_out:
		for ring: int in 4:
			draw_rect(area.grow(3.0 + ring * 3.0), Color(Kit.GOLD_LIGHT, 0.4 - ring * 0.09))
	Kit.plate(self, Kit.box(area), ground, 4.0, Vector2(5, 6))
	draw_rect(Rect2(area.position.x + 2.0, area.end.y - 9.0, area.size.x - 4.0, 7.0), _colors[index] if not is_out else _colors[index].darkened(0.5))
	var word := _names[index].to_upper()
	var letters := Kit.fit(Kit.UPRIGHT, word, 20, area.size.x - 14.0)
	draw_string(Kit.UPRIGHT, Vector2(area.position.x, area.end.y - 20.0 + letters * 0.1), word, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, letters, Palette.INK)
	draw_set_transform(Vector2.ZERO)


func _draw_word() -> void:
	var who := _names[_starter]
	var word := ("%s começa!" % who).to_upper()
	var letters := Kit.fit(Kit.LETTERS, word, WORD, size.x - 120.0)
	var pop := 1.0 + 0.5 * exp(-_since_landing() * 11.0)
	var base := Vector2(size.x / 2.0, _card(0).end.y + 118.0)
	draw_set_transform(base, -0.03, Vector2.ONE * pop)
	var at := Vector2(-Kit.wide(Kit.LETTERS, word, letters) / 2.0, 0)
	draw_string_outline(Kit.LETTERS, at + Vector2(4, 7), word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 16, Palette.INK)
	draw_string_outline(Kit.LETTERS, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 16, Palette.INK)
	draw_string(Kit.LETTERS, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Palette.CLOCK)
	draw_set_transform(Vector2.ZERO)
