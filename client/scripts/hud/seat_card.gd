class_name SeatCard
extends Button
## A person at the table: the face, the name and what is public about them. When the turn comes the
## card grows, turns gold, says what is being decided and glows until the turn is over.

const FACE := 46.0
const FACE_IN_TURN := 70.0
const PAD := 6.0
const STRIPE := 13.0
const TALL := 58.0
const TALL_IN_TURN := 84.0
## With the table full.
const FACE_SMALL := 34.0
const TALL_SMALL := 46.0
## Room at the right for the shadow and for the step toward the board.
const SPARE := 10.0
const STEP := 5.0
const GROW_SECONDS := 0.4
## The slab with the name of whoever is spoken to.
const TO_TALL := 18.0
const TO_LETTERS := 11

## Leaves room for more people.
var is_small := false:
	set(value):
		is_small = value
		_shape()

var _id := MatchData.NOBODY
var _portrait := Portrait.create(-1, Vector2.ONE * FACE)
var _front := Control.new()
var _name := ""
var _note := ""
var _task := ""
var _color := Palette.NEUTRAL
var _in_turn := false
var _jailed := false
var _cards := 0
var _line := ""
## Who it is said to, when it is to somebody.
var _to := ""
var _to_color := Palette.INK
var _talk_left := 0.0
var _talk_time := 0.0
var _time := 0.0
var _growing: Tween
## From 0, waiting, to 1, in turn. It may go a little past 1 while it arrives.
var _lift := 0.0:
	set(value):
		_lift = value
		_shape()


func _init() -> void:
	theme_type_variation = &"BareButton"
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_portrait.border = 2.5
	# The card decides its size, and a full table needs it smaller than it was born.
	_portrait.custom_minimum_size = Vector2.ZERO
	_portrait.is_alive = true
	add_child(_portrait)
	# Over the face, so it is drawn by a child that comes after it.
	_front.mouse_filter = MOUSE_FILTER_IGNORE
	_front.set_anchors_preset(PRESET_FULL_RECT)
	_front.draw.connect(_draw_front)
	add_child(_front)
	_shape()


func is_of(player: int) -> bool:
	return _id == player


func setup(data: MatchData, id: int) -> void:
	_id = id
	_name = "Você" if id == data.me else data.player_name(id)
	_color = data.player_color(id)
	tooltip_text = "Ver %s" % data.player_name(id)
	_portrait.character = data.character(id)


## Makes a face and may say something, inside the card. What is said to one person has their name.
func feel(pose: StringName, line: String, seconds: float, data: MatchData = null, to := MatchData.NOBODY) -> void:
	_portrait.feel(pose, seconds)
	if not line.is_empty():
		_line = line
		_to = "" if to == MatchData.NOBODY else ("para " + ("você" if to == data.me else Cast.short_title(data.character(to)))).to_upper()
		_to_color = Palette.INK if to == MatchData.NOBODY else data.player_color(to)
		_talk_left = seconds
		_talk_time = 0.0
		queue_redraw()


func refresh(data: MatchData) -> void:
	var player := data.player(_id)
	var trouble := TurnText.trouble(data, _id)
	_jailed = player.get("jailed") != null
	_note = GoalsText.titles(data.properties_of(_id).size()) if trouble.is_empty() else trouble
	_cards = player.get("cards", 0) if trouble.is_empty() else 0
	_task = TurnText.task(data)
	_portrait.faded = player["bankrupt"] or not data.is_connected_now(_id)
	_take_turn(_id == data.turn())
	queue_redraw()
	_front.queue_redraw()


func _take_turn(yes: bool) -> void:
	if yes == _in_turn:
		return
	_in_turn = yes
	if _growing != null:
		_growing.kill()
	if Preferences.calm or not is_inside_tree():
		_lift = 1.0 if yes else 0.0
		return
	_growing = create_tween()
	_growing.tween_property(self, "_lift", 1.0 if yes else 0.0, GROW_SECONDS).set_trans(Tween.TRANS_BACK if yes else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _talk_left > 0.0:
		_talk_left -= delta
		_talk_time += delta
		if _talk_left <= 0.0:
			_line = ""
		queue_redraw()
	if _in_turn and not Preferences.calm:
		_time += delta
		queue_redraw()


# --- Shape: what a larger card changes ---

func _shape() -> void:
	custom_minimum_size.y = lerpf(TALL_SMALL if is_small else TALL, TALL_IN_TURN, _lift)
	var side := lerpf(FACE_SMALL if is_small else FACE, FACE_IN_TURN, _lift)
	_portrait.position = Vector2(PAD + STEP * _lift, PAD)
	_portrait.size = Vector2.ONE * side
	queue_redraw()
	_front.queue_redraw()


func _card() -> Rect2:
	return Rect2(STEP * _lift, 0, size.x - SPARE, size.y)


## Where the name and the rest go, beside the face.
func _words() -> Rect2:
	var card := _card()
	var left := _portrait.position.x + _portrait.size.x + 9.0
	return Rect2(left, card.position.y, card.end.x - STRIPE - 5.0 - left, card.size.y)


# --- Drawing ---

func _draw() -> void:
	var card := _card()
	if _in_turn:
		_draw_glow(card)
	_draw_ground(card)
	draw_rect(Rect2(card.end.x - STRIPE + 2.0, 1.5, STRIPE - 3.5, card.size.y - 3.0), _color)
	draw_rect(Rect2(card.end.x - STRIPE, 0, 2, card.size.y), Palette.INK)
	var words := _words()
	if not _line.is_empty():
		_draw_talk(Rect2(words.position + Vector2(-5, 4), Vector2(words.size.x + 7.0, _portrait.size.y + 4.0)))
	elif _in_turn:
		_draw_turn(words)
	else:
		_draw_waiting(words)
	if has_focus(true):
		draw_rect(card.grow(1.0), Palette.SIGNED, false, 3.0)


func _draw_ground(card: Rect2) -> void:
	Kit.plate(self, Kit.box(card), _ground(), 3.0, Vector2(4, 5))
	if _in_turn:
		Kit.halftone(self, Kit.inside(Kit.box(card), 2.0), Palette.STRIKE, PackedFloat32Array([0.0, 0.1, 0.34, 0.12]), 7.0)


func _ground() -> Color:
	return Palette.CLOCK if _in_turn else (Kit.GOLD_LIGHT if is_hovered() else Kit.CREAM)


## Light around the card, that breathes.
func _draw_glow(card: Rect2) -> void:
	var breath := 0.75 + 0.25 * sin(_time * 3.6)
	for ring: int in 5:
		draw_rect(card.grow(2.0 + ring * 2.0), Color(Kit.GOLD_LIGHT, (0.42 - ring * 0.08) * breath))


func _draw_waiting(words: Rect2) -> void:
	var title := _name.to_upper()
	var lines := Vector2(21, 38) if is_small else Vector2(27, 46)
	draw_string(Kit.UPRIGHT, words.position + Vector2(0, lines.x), title, HORIZONTAL_ALIGNMENT_LEFT, words.size.x, Kit.fit(Kit.UPRIGHT, title, 17 if is_small else 20, words.size.x), Palette.INK)
	_draw_note(Vector2(words.position.x, lines.y), words)


## The name on a red slab, the task under it and what is always there at the foot.
func _draw_turn(words: Rect2) -> void:
	_draw_slab(_name, Rect2(words.position + Vector2(-3, 7), Vector2(words.size.x + 3.0, 28)))
	_draw_task(words.position + Vector2(0, 52), words.size.x)
	_draw_note(words.position + Vector2(0, 70), words)


func _draw_slab(text: String, area: Rect2) -> void:
	var slab := Kit.slab(area, 6.0)
	Kit.plate(self, slab, Palette.STRIKE, 2.5, Vector2(2, 3))
	var title := text.to_upper()
	var letters := Kit.fit(Kit.UPRIGHT, title, 20, area.size.x - 14.0)
	var base := Vector2(area.position.x, area.get_center().y + letters * 0.36)
	draw_string_outline(Kit.UPRIGHT, base + Vector2(1, 1.5), title, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, letters, 5, Palette.INK)
	draw_string(Kit.UPRIGHT, base, title, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, letters, Kit.CREAM)


func _draw_task(at: Vector2, room: float) -> void:
	var task := _task.to_upper()
	draw_string(Kit.UPRIGHT, at, task, HORIZONTAL_ALIGNMENT_LEFT, room, Kit.fit(Kit.UPRIGHT, task, 15, room), Palette.INK)


func _draw_note(at: Vector2, words: Rect2) -> void:
	draw_string(Kit.STRONG, at, _note, HORIZONTAL_ALIGNMENT_LEFT, words.size.x, 14, Palette.INK)
	# How many cards are in the hand is public. Which ones, never.
	for item: int in mini(_cards, 5):
		draw_set_transform(Vector2(words.end.x - 5.0 - item * 7.0, at.y - 5.0), 0.14)
		draw_rect(Rect2(-5, -7, 10, 14), Palette.STRIKE)
		draw_rect(Rect2(-5, -7, 10, 14), Palette.INK, false, 2.0)
	draw_set_transform(Vector2.ZERO)


## The words take the place of the name, so they never cover anything else.
func _draw_talk(area: Rect2) -> void:
	var pop := 1.0 if Preferences.calm else minf(1.0, _talk_time / 0.12)
	var bubble := Rect2(area.position + area.size * (1.0 - pop) * 0.3, area.size * lerpf(0.7, 1.0, pop))
	var middle := bubble.get_center().y
	var head := 0.0 if _to.is_empty() else TO_TALL - 6.0
	var shape := PackedVector2Array([
		bubble.position + Vector2(6, 0), Vector2(bubble.end.x - 4, bubble.position.y), Vector2(bubble.end.x, bubble.position.y + 5), Vector2(bubble.end.x, bubble.end.y - 5),
		bubble.end - Vector2(4, 0), Vector2(bubble.position.x + 6, bubble.end.y), Vector2(bubble.position.x + 1, middle + 9), Vector2(bubble.position.x - 9, middle + 3), Vector2(bubble.position.x + 1, middle - 4)])
	draw_colored_polygon(shape, Color.WHITE)
	Kit.edge(self, shape, Palette.INK, 2.5)
	var room := bubble.size.x - 14.0
	var letters := 16
	while letters > 11 and Kit.STRONG.get_multiline_string_size(_line, HORIZONTAL_ALIGNMENT_CENTER, room, letters).y > bubble.size.y - 4.0 - head:
		letters -= 1
	var tall := Kit.STRONG.get_multiline_string_size(_line, HORIZONTAL_ALIGNMENT_CENTER, room, letters).y
	draw_multiline_string(Kit.STRONG, Vector2(bubble.position.x + 8.0, middle + head / 2.0 - tall / 2.0 + Kit.STRONG.get_ascent(letters)), _line, HORIZONTAL_ALIGNMENT_CENTER, room, letters, -1, Palette.INK)
	if not _to.is_empty():
		var wide := minf(Kit.wide(Kit.UPRIGHT, _to, TO_LETTERS) + 18.0, bubble.size.x)
		var slab := Kit.slab(Rect2(bubble.position + Vector2(8, -5), Vector2(wide, TO_TALL)), 4.0)
		draw_colored_polygon(slab, _to_color)
		Kit.edge(self, slab, Palette.INK, 1.5)
		draw_string(Kit.UPRIGHT, bubble.position + Vector2(8, TO_TALL - 9.0), _to, HORIZONTAL_ALIGNMENT_CENTER, wide, TO_LETTERS, Kit.CREAM if _to_color.get_luminance() < 0.4 else Palette.INK)


func _draw_front() -> void:
	if not _jailed:
		return
	var face := Rect2(_portrait.position, _portrait.size)
	for bar: int in 4:
		_front.draw_rect(Rect2(face.position.x + face.size.x * (0.11 + bar * 0.24), face.position.y, 3, face.size.y), Palette.INK)
