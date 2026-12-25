class_name CardReveal
extends Control
## Full-screen comic cutscene for public card reveals (Sorte ou Revés, city events, and public
## card effects) so every viewer reads the card and rule without opening a dialog. Never takes
## the mouse and never reveals private cards kept in a player's hand.

const HOLD_SECONDS := 3.2
const EXIT_SECONDS := 0.24
const RAYS := 28
const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")
const TEXT: Font = preload("res://fonts/sinalizacao.tres")
const STRONG: Font = preload("res://fonts/sinalizacao_negrito.tres")

var _code := ""
var _headline := ""
var _character := -1
var _time := 0.0
var _active := false
var _card: CardView


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


func show_card(code: String, player_name: String, character: int, headline := "") -> void:
	clear()
	_code = code
	_character = character
	if headline.is_empty():
		var face := Cards.face(code)
		_headline = "%s tirou %s!" % [player_name, Cards.FAMILY_NAMES[face.family]] if not player_name.is_empty() else Cards.FAMILY_NAMES[face.family]
	else:
		_headline = headline
	_time = 0.0
	_active = true
	_card = CardView.create(code)
	add_child(_card)
	_position_card()
	if not Preferences.calm:
		_card.deal(Vector2(-size.x * 0.3, size.y * 0.25), 0.06, true)
	show()
	queue_redraw()


func clear() -> void:
	_active = false
	_time = 0.0
	if _card != null and is_instance_valid(_card):
		_card.queue_free()
	_card = null
	hide()


func is_busy() -> bool:
	return _active


func _process(delta: float) -> void:
	if not _active:
		return
	_time += delta
	var total := HOLD_SECONDS + EXIT_SECONDS
	if _time >= total:
		clear()
		return
	_position_card()
	var fade := clampf((total - _time) / EXIT_SECONDS, 0.0, 1.0)
	modulate.a = fade if Preferences.calm else minf(1.0, fade * 1.15)
	if _time > HOLD_SECONDS and not Preferences.calm and _card != null:
		var out := (_time - HOLD_SECONDS) / EXIT_SECONDS
		_card.position.x -= pow(out, 2.0) * size.x * 0.16
	queue_redraw()


func _position_card() -> void:
	if _card == null or not is_instance_valid(_card):
		return
	var card_scale := clampf(size.y / 500.0, 1.1, 1.55)
	_card.scale = Vector2.ONE * card_scale
	var center := Vector2(size.x * 0.31, size.y * 0.56)
	_card.position = center - CardView.SIZE / 2.0


func _draw() -> void:
	if not _active or size.x < 40.0:
		return
	var face := Cards.face(_code)
	var accent := Cards.FAMILY_COLORS[face.family]
	var calm := Preferences.calm
	var open := 1.0 if calm else _ease(clampf(_time / 0.18, 0.0, 1.0))

	# Full-screen darkened backdrop so every viewer focuses on the revealed card.
	draw_rect(Rect2(Vector2.ZERO, size), Color(Palette.INK, 0.62 * open))

	# Diagonal comic slash band spanning the entire width of the screen.
	var mid_y := size.y * 0.54
	var half_h := size.y * 0.36 * open
	var slant := size.x * 0.055
	var band := PackedVector2Array([
		Vector2(-30.0, mid_y - half_h + slant * 0.4),
		Vector2(size.x + 30.0, mid_y - half_h - slant * 0.4),
		Vector2(size.x + 30.0, mid_y + half_h - slant * 0.4),
		Vector2(-30.0, mid_y + half_h + slant * 0.4),
	])
	draw_colored_polygon(Kit.moved(band, Vector2(0.0, 10.0)), Palette.INK)
	draw_colored_polygon(band, Palette.INK)
	var inner := Kit.inside(band, 5.0)
	draw_colored_polygon(inner, accent.darkened(0.18))
	_draw_rays(inner, Vector2(size.x * 0.31, mid_y), accent.lightened(0.14), open)
	Kit.halftone(self, inner, Palette.PAPER, PackedFloat32Array([0.08, 0.24, 0.18, 0.06]), 10.0)
	Kit.edge(self, inner, Kit.CREAM, 3.0)

	# Crisp comic lightning flash on arrival.
	if not calm and _time < 0.14:
		var flash := (1.0 - _time / 0.14) * 0.55
		draw_rect(Rect2(Vector2.ZERO, size), Color(Kit.CREAM, flash))

	# Headline ribbon across the upper area with optional character portrait.
	_draw_headline(open, accent)

	# Large readable rule panel on the right half.
	_draw_rule_panel(face, accent, open)


func _draw_rays(clip_poly: PackedVector2Array, focus: Vector2, color: Color, open: float) -> void:
	if open <= 0.1:
		return
	var reach := size.length()
	var spin := 0.0 if Preferences.calm else _time * 0.18
	for index: int in RAYS:
		var angle := TAU * index / RAYS + spin
		var thick := 0.045 + 0.02 * absf(sin(index * 4.7))
		var wedge := PackedVector2Array([
			focus,
			focus + Vector2.from_angle(angle) * reach,
			focus + Vector2.from_angle(angle + thick) * reach,
		])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(clip_poly, wedge):
			draw_colored_polygon(part, color)


func _draw_headline(open: float, accent: Color) -> void:
	var title := _headline.to_upper()
	var letters := Kit.fit(LETTERS, title, 34, size.x * 0.68)
	var face_size := 72.0 if _character >= 0 else 0.0
	var text_w := Kit.wide(LETTERS, title, letters)
	var total_w := minf(size.x * 0.86, text_w + face_size + 76.0)
	var bar_h := 58.0
	var slide := 0.0 if Preferences.calm else -(1.0 - open) * size.x * 0.18
	var left := (size.x - total_w) / 2.0 + slide
	var top := size.y * 0.085
	var ribbon := Kit.slab(Rect2(left, top, total_w, bar_h), 12.0)
	Kit.plate(self, ribbon, Palette.STRIKE if accent != Palette.STRIKE else Palette.DEBT, 4.0, Vector2(6, 7))
	Kit.edge(self, Kit.inside(ribbon, 4.0), Kit.CREAM, 2.0)
	var text_left := left + 26.0
	if _character >= 0:
		var picture := Cast.face(_character, &"shock", true)
		var slot := Rect2(left + 14.0, top - 14.0, 68.0, 74.0)
		var frame := Kit.slab(slot, 6.0)
		Kit.plate(self, frame, Cast.color(_character), 3.0, Vector2(3, 4))
		if picture != null:
			var placed := Cutout.place(picture, slot.grow(-3.0), false, Cast.face_room(_character, &"shock"))
			Cutout.draw(self, picture, placed)
		text_left = slot.end.x + 18.0
	var base := Vector2(text_left, top + bar_h * 0.5 + letters * 0.34)
	draw_string_outline(LETTERS, base + Vector2(3, 4), title, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 8, Palette.INK)
	draw_string(LETTERS, base, title, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Kit.CREAM)


func _draw_rule_panel(face: Cards.Face, accent: Color, open: float) -> void:
	var slide := 0.0 if Preferences.calm else (1.0 - open) * size.x * 0.16
	var panel := Rect2(size.x * 0.49 + slide, size.y * 0.36, size.x * 0.41, size.y * 0.39)
	var slab := Kit.slab(panel, 14.0)
	Kit.plate(self, slab, Kit.CREAM, 4.5, Vector2(8, 10))
	Kit.edge(self, Kit.inside(slab, 5.0), Palette.INK, 2.0)

	# Family tag across top edge.
	var family_text := Cards.FAMILY_NAMES[face.family].to_upper()
	var tag_w := Kit.wide(STRONG, family_text, 18) + 34.0
	var tag := Kit.slab(Rect2(panel.position.x + 28.0, panel.position.y - 16.0, tag_w, 34.0), 7.0)
	Kit.plate(self, tag, accent, 3.0, Vector2(3, 4))
	draw_string(STRONG, Vector2(panel.position.x + 28.0, panel.position.y + 8.0), family_text, HORIZONTAL_ALIGNMENT_CENTER, tag_w, 18, Palette.INK)

	# Title and full rule text.
	var pad_x := 34.0
	var inner_w := panel.size.x - pad_x * 2.0 - 12.0
	var title := face.title.to_upper()
	var title_size := Kit.fit(LETTERS, title, 40, inner_w)
	var title_pos := Vector2(panel.position.x + pad_x, panel.position.y + 72.0)
	if face.family == Cards.Family.ATTACK:
		draw_string_outline(LETTERS, title_pos + Vector2(2, 3), title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, 6, Palette.INK)
		draw_string(LETTERS, title_pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, Palette.CLOCK)
	else:
		draw_string(LETTERS, title_pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, Palette.INK)

	var rule_size := clampi(int(panel.size.y * 0.115), 20, 28)
	draw_multiline_string(TEXT, Vector2(panel.position.x + pad_x, panel.position.y + 112.0), face.rule, HORIZONTAL_ALIGNMENT_LEFT, inner_w, rule_size, 4, Palette.INK)

	# Usage footer line.
	var foot_y := panel.end.y - 26.0
	draw_dashed_line(Vector2(panel.position.x + pad_x, foot_y - 20.0), Vector2(panel.end.x - pad_x, foot_y - 20.0), Color(Palette.INK, 0.55), 2.0, 7.0)
	draw_string(STRONG, Vector2(panel.position.x + pad_x, foot_y), Cards.FAMILY_USES[face.family], HORIZONTAL_ALIGNMENT_LEFT, inner_w, 17, Color(Palette.INK, 0.82))


func _ease(share: float) -> float:
	return 1.0 - pow(1.0 - share, 3.0)
