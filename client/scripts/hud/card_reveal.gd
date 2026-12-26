class_name CardReveal
extends Control
## A card in front of everybody: what it is called, what it does, how much it costs or gives and,
## when it stays in the hand, when and on whom it works. It stays for as long as it takes to read
## and a click sends it away. A card that goes to a hand is only shown to the owner of that hand.

signal closed

## Time to notice it, plus the time to read each word.
const NOTICE_SECONDS := 3.4
const WORD_SECONDS := 0.24
const LONGEST_SECONDS := 11.0
## There may be many presents in a row, and each one says a single thing.
const GIFT_SECONDS := 4.2
## A click that was meant for something else does not count.
const DEAF_SECONDS := 0.5
const EXIT_SECONDS := 0.24
const RAYS := 28
const PAD := 32.0
const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")
const TEXT: Font = preload("res://fonts/sinalizacao.tres")
const STRONG: Font = preload("res://fonts/sinalizacao_negrito.tres")


## One card waiting to be shown.
class Notice:
	var code := ""
	var headline := ""
	var character := -1
	## What moved because of it, already in words. Empty when no money did.
	var verdict := ""
	var is_private := false
	var is_cost := false

	func _init(code_: String, headline_: String, character_: int, verdict_ := "", is_private_ := false, is_cost_ := false) -> void:
		code = code_
		headline = headline_
		character = character_
		verdict = verdict_
		is_private = is_private_
		is_cost = is_cost_


var _now: Notice
var _queue: Array[Notice] = []
var _time := 0.0
var _hold := 0.0
var _card: CardView


func _ready() -> void:
	hide()


## Shows it now, or after the ones already waiting.
func tell(notice: Notice) -> void:
	if _now == null:
		_begin(notice)
	else:
		_queue.append(notice)


## How long this card stays if nobody touches it.
static func seconds_for(notice: Notice) -> float:
	if Cards.face(notice.code).family == Cards.Family.GIFT:
		return GIFT_SECONDS
	var words := Cards.face(notice.code).rule.split(" ").size() + notice.headline.split(" ").size()
	for item: Array in Cards.usage(notice.code):
		words += String(item[1]).split(" ").size()
	return minf(NOTICE_SECONDS + words * WORD_SECONDS, LONGEST_SECONDS)


func clear() -> void:
	_queue.clear()
	_end()


func is_busy() -> bool:
	return _now != null


## Whoever has already read it goes on.
func dismiss() -> void:
	if _now != null and _time > DEAF_SECONDS:
		_time = maxf(_time, _hold)


func _begin(notice: Notice) -> void:
	_now = notice
	_time = 0.0
	_hold = seconds_for(notice)
	if _card != null:
		_card.queue_free()
	_card = CardView.create(notice.code)
	add_child(_card)
	_position_card()
	if not Preferences.calm:
		_card.deal(Vector2(-size.x * 0.3, size.y * 0.25), 0.06, true)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	show()
	queue_redraw()


func _end() -> void:
	var was_busy := _now != null
	_now = null
	if _card != null:
		_card.queue_free()
		_card = null
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	if not _queue.is_empty():
		_begin(_queue.pop_front())
	elif was_busy:
		closed.emit()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed:
		accept_event()
		dismiss()


## Before the keys of the match, unless somebody is writing in a window over it.
func _input(event: InputEvent) -> void:
	if _now == null or not is_visible_in_tree() or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if event is InputEventKey and (event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		dismiss()


func _process(delta: float) -> void:
	if _now == null:
		return
	_time += delta
	var total := _hold + EXIT_SECONDS
	if _time >= total:
		_end()
		return
	_position_card()
	var fade := clampf((total - _time) / EXIT_SECONDS, 0.0, 1.0)
	modulate.a = fade if Preferences.calm else minf(1.0, fade * 1.15)
	if _time > _hold and not Preferences.calm:
		_card.position.x -= pow((_time - _hold) / EXIT_SECONDS, 2.0) * size.x * 0.16
	queue_redraw()


func _position_card() -> void:
	_card.scale = Vector2.ONE * clampf(size.y / 500.0, 1.1, 1.55)
	_card.position = Vector2(size.x * 0.26, size.y * 0.56) - CardView.SIZE / 2.0


func _draw() -> void:
	if _now == null or size.x < 40.0:
		return
	var face := Cards.face(_now.code)
	var accent := Cards.FAMILY_COLORS[face.family]
	var calm := Preferences.calm
	var open := 1.0 if calm else _ease(clampf(_time / 0.18, 0.0, 1.0))
	draw_rect(Rect2(Vector2.ZERO, size), Color(Palette.INK, 0.62 * open))
	# A diagonal band across the whole screen.
	var mid_y := size.y * 0.54
	var half_h := size.y * 0.38 * open
	var slant := size.x * 0.055
	var band := PackedVector2Array([
		Vector2(-30.0, mid_y - half_h + slant * 0.4), Vector2(size.x + 30.0, mid_y - half_h - slant * 0.4),
		Vector2(size.x + 30.0, mid_y + half_h - slant * 0.4), Vector2(-30.0, mid_y + half_h + slant * 0.4)])
	draw_colored_polygon(Kit.moved(band, Vector2(0.0, 10.0)), Palette.INK)
	draw_colored_polygon(band, Palette.INK)
	var inner := Kit.inside(band, 5.0)
	draw_colored_polygon(inner, accent.darkened(0.18))
	_draw_rays(inner, Vector2(size.x * 0.26, mid_y), accent.lightened(0.14), open)
	Kit.halftone(self, inner, Palette.PAPER, PackedFloat32Array([0.08, 0.24, 0.18, 0.06]), 10.0)
	Kit.edge(self, inner, Kit.CREAM, 3.0)
	if not calm and _time < 0.14:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Kit.CREAM, (1.0 - _time / 0.14) * 0.55))
	_draw_headline(open, accent)
	_draw_rule_panel(face, accent, open)
	_draw_clock()


func _draw_rays(clip_poly: PackedVector2Array, focus: Vector2, color: Color, open: float) -> void:
	if open <= 0.1:
		return
	var reach := size.length()
	var spin := 0.0 if Preferences.calm else _time * 0.1
	for index: int in RAYS:
		var angle := TAU * index / RAYS + spin
		var thick := 0.045 + 0.02 * absf(sin(index * 4.7))
		var wedge := PackedVector2Array([focus, focus + Vector2.from_angle(angle) * reach, focus + Vector2.from_angle(angle + thick) * reach])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(clip_poly, wedge):
			draw_colored_polygon(part, color)


func _draw_headline(open: float, accent: Color) -> void:
	var title := _now.headline.to_upper()
	var letters := Kit.fit(LETTERS, title, 34, size.x * 0.68)
	var has_face := Cast.is_valid(_now.character)
	var total_w := minf(size.x * 0.86, Kit.wide(LETTERS, title, letters) + (72.0 if has_face else 0.0) + 76.0)
	var bar_h := 58.0
	var slide := 0.0 if Preferences.calm else -(1.0 - open) * size.x * 0.18
	var left := (size.x - total_w) / 2.0 + slide
	var top := size.y * 0.075
	var ribbon := Kit.slab(Rect2(left, top, total_w, bar_h), 12.0)
	Kit.plate(self, ribbon, Palette.STRIKE if accent != Palette.STRIKE else Palette.DEBT, 4.0, Vector2(6, 7))
	Kit.edge(self, Kit.inside(ribbon, 4.0), Kit.CREAM, 2.0)
	var text_left := left + 26.0
	if has_face:
		var pose := Cast.CALM if _now.is_private else (&"shock" if _now.is_cost or (not _now.verdict.begins_with("Recebe") and Cards.costs(_now.code)) else &"smug")
		var picture := Cast.face(_now.character, pose, true)
		var slot := Rect2(left + 14.0, top - 14.0, 68.0, 74.0)
		Kit.plate(self, Kit.slab(slot, 6.0), Cast.color(_now.character), 3.0, Vector2(3, 4))
		Cutout.draw(self, picture, Cutout.place(picture, slot.grow(-3.0), false, Cast.face_room(_now.character, pose)))
		text_left = slot.end.x + 18.0
	var base := Vector2(text_left, top + bar_h * 0.5 + letters * 0.34)
	draw_string_outline(LETTERS, base + Vector2(3, 4), title, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 8, Palette.INK)
	draw_string(LETTERS, base, title, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Kit.CREAM)


## Everything there is to read, from top to bottom. It is as tall as what is written on it.
func _draw_rule_panel(face: Cards.Face, accent: Color, open: float) -> void:
	var slide := 0.0 if Preferences.calm else (1.0 - open) * size.x * 0.16
	var wide := size.x * 0.5
	var room := wide - PAD * 2.0 - 12.0
	var uses := Cards.usage(_now.code)
	var rule_size := 25 if uses.is_empty() else 21
	var rule_tall := _tall(TEXT, face.rule, rule_size, room)
	var tall := 84.0 + rule_tall + 22.0
	for item: Array in uses:
		tall += _tall(STRONG, item[1], 17, room - 96.0) + 14.0
	if not _now.verdict.is_empty():
		tall += 66.0
	elif uses.is_empty():
		tall += 30.0
	var panel := Rect2(size.x * 0.43 + slide, size.y * 0.555 - tall / 2.0, wide, tall)
	var slab := Kit.slab(panel, 14.0)
	Kit.plate(self, slab, Kit.CREAM, 4.5, Vector2(8, 10))
	Kit.edge(self, Kit.inside(slab, 5.0), Palette.INK, 2.0)
	var left := panel.position.x + PAD
	var family := Cards.FAMILY_NAMES[face.family].to_upper()
	var tag_w := Kit.wide(STRONG, family, 18) + 34.0
	Kit.plate(self, Kit.slab(Rect2(left - 6.0, panel.position.y - 16.0, tag_w, 34.0), 7.0), accent, 3.0, Vector2(3, 4))
	draw_string(STRONG, Vector2(left - 6.0, panel.position.y + 8.0), family, HORIZONTAL_ALIGNMENT_CENTER, tag_w, 18, Palette.INK)
	var y := panel.position.y + 62.0
	var title := face.title.to_upper()
	draw_string(LETTERS, Vector2(left, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fit(LETTERS, title, 40, room), Palette.INK)
	y += 14.0
	draw_multiline_string(TEXT, Vector2(left, y + rule_size), face.rule, HORIZONTAL_ALIGNMENT_LEFT, room, rule_size, -1, Palette.INK)
	y += rule_tall + 12.0
	if not uses.is_empty() or _now.verdict.is_empty():
		draw_dashed_line(Vector2(left, y + 4.0), Vector2(panel.end.x - PAD, y + 4.0), Color(Palette.INK, 0.55), 2.0, 7.0)
	y += 14.0
	for item: Array in uses:
		var lines := _tall(STRONG, item[1], 17, room - 96.0)
		draw_colored_polygon(Kit.slab(Rect2(left, y, 84, 23), 5.0), Palette.INK)
		draw_string(Kit.UPRIGHT, Vector2(left, y + 17), String(item[0]).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 84, 15, Kit.CREAM)
		draw_multiline_string(STRONG, Vector2(left + 96.0, y + 17), item[1], HORIZONTAL_ALIGNMENT_LEFT, room - 96.0, 17, -1, Palette.INK)
		y += maxf(lines, 23.0) + 11.0
	if not _now.verdict.is_empty():
		var is_cost := _now.is_cost or (not _now.verdict.begins_with("Recebe") and Cards.costs(_now.code))
		var plate := Kit.slab(Rect2(left, y - 4.0, room, 48), 9.0)
		Kit.plate(self, plate, Palette.STRIKE if is_cost else Palette.CLOCK, 3.0, Vector2(3, 4))
		var words := _now.verdict.to_upper()
		var letters := Kit.fit(Kit.UPRIGHT, words, 29, room - 30.0)
		draw_string(Kit.UPRIGHT, Vector2(left, y + 20.0 + letters * 0.36), words, HORIZONTAL_ALIGNMENT_CENTER, room, letters, Kit.CREAM if is_cost else Palette.INK)
	elif uses.is_empty():
		draw_string(STRONG, Vector2(left, y + 17.0), Cards.FAMILY_USES[face.family], HORIZONTAL_ALIGNMENT_LEFT, room, 17, Color(Palette.INK, 0.82))


## How much time is left, and that there is no need to wait for it.
func _draw_clock() -> void:
	var words := "Clique para continuar"
	var wide := 250.0
	var at := Vector2((size.x - wide) / 2.0, size.y - 42.0)
	Kit.plate(self, Kit.slab(Rect2(at, Vector2(wide, 32)), 8.0), Palette.INK, 0.0, Vector2.ZERO)
	var left := clampf(1.0 - _time / _hold, 0.0, 1.0)
	if left > 0.02:
		draw_colored_polygon(Kit.slab(Rect2(at + Vector2(6, 25), Vector2((wide - 18.0) * left + 6.0, 4)), 2.0), Palette.CLOCK)
	draw_string(STRONG, at + Vector2(0, 19), words, HORIZONTAL_ALIGNMENT_CENTER, wide, 16, Kit.CREAM)


func _tall(font: Font, text: String, letters: int, room: float) -> float:
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, room, letters).y


func _ease(share: float) -> float:
	return 1.0 - pow(1.0 - share, 3.0)
