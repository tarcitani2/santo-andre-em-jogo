class_name CastSheet
extends Control
## The right side: red wall, a pile of papers, the cast in pages of six and what is known about
## the one on stage. The secret ones come in pages of their own, only where they were unlocked.

signal picked(character: int)
signal looked_at(character: int)
signal looked_away

const PAPER := Rect2(716, 76, 522, 602)
const FACT := Rect2(728, 498, 478, 164)
const PER_PAGE := 6
## The red wall starts here at the top and at the foot of the window.
const EDGE_TOP := 762.0
const EDGE_FOOT := 657.0

var tiles: Array[CastTile] = []

var _who := 0
var _page := 0
var _chips := HBoxContainer.new()
var _prev_btn: Button
var _next_btn: Button
var _page_label := Label.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_PASS
	texture_repeat = TEXTURE_REPEAT_ENABLED
	for character: int in Cast.count():
		var slot := _order(character) % PER_PAGE
		var tile := CastTile.create(character, 0.08 + slot * 0.045)
		tile.position = Vector2(752 + (slot % 3) * 158, 138 + (slot / 3) * 180)
		tile.size = CastTile.SIDE
		tile.pressed.connect(picked.emit.bind(character))
		tile.looked_at.connect(looked_at.emit)
		tile.looked_away.connect(looked_away.emit)
		tiles.append(tile)
		add_child(tile)
	_build_pager()
	_chips.position = FACT.position + Vector2(18, 121)
	_chips.add_theme_constant_override(&"separation", 9)
	_chips.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_chips)
	_apply_page(false)


func _build_pager() -> void:
	_prev_btn = _page_key("<", Vector2(1078, 92), func() -> void: _set_page(_page - 1))
	_next_btn = _page_key(">", Vector2(1174, 92), func() -> void: _set_page(_page + 1))
	_page_label.position = Vector2(1114, 94)
	_page_label.size = Vector2(60, 30)
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_page_label.add_theme_font_override(&"font", Kit.UPRIGHT)
	_page_label.add_theme_font_size_override(&"font_size", 18)
	_page_label.add_theme_color_override(&"font_color", Palette.INK)
	_page_label.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_page_label)


func _page_key(caption: String, at: Vector2, action: Callable) -> Button:
	var key := Button.new()
	key.text = caption
	key.position = at
	key.size = Vector2(34, 30)
	key.theme_type_variation = &"LineButton"
	key.focus_mode = Control.FOCUS_NONE
	key.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	key.pressed.connect(action)
	add_child(key)
	return key


## The place inside its own group.
static func _order(character: int) -> int:
	return character - (Cast.open_count() if Cast.is_secret(character) else 0)


static func _open_pages() -> int:
	return ceili(float(Cast.open_count()) / PER_PAGE)


static func _page_of(character: int) -> int:
	return _order(character) / PER_PAGE + (_open_pages() if Cast.is_secret(character) else 0)


func _page_count() -> int:
	return _open_pages() + (ceili(float(Cast.count() - Cast.open_count()) / PER_PAGE) if Preferences.secret_cast else 0)


func _set_page(next: int) -> void:
	var clamped := posmod(next, _page_count())
	if clamped == _page:
		return
	_page = clamped
	_apply_page(true)


## Opens the page where somebody is.
func turn_to(character: int) -> void:
	_set_page(_page_of(character))


func _apply_page(animate: bool) -> void:
	for tile: CastTile in tiles:
		var shown := _page_of(tile.character) == _page
		tile.visible = shown
		if shown and animate:
			tile.deal()
	var total := _page_count()
	var many := total > 1
	_prev_btn.visible = many
	_next_btn.visible = many
	_page_label.visible = many
	_page_label.text = "%d / %d" % [_page + 1, total]
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if _page_count() <= 1:
		return
	if event is InputEventMouseButton:
		var btn := event as InputEventMouseButton
		if btn.pressed and btn.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_page(_page + 1)
			accept_event()
		elif btn.pressed and btn.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_page(_page - 1)
			accept_event()


func deal(mine: int, taken: Array[int]) -> void:
	_page = clampi(_page_of(mine), 0, _page_count() - 1)
	for tile: CastTile in tiles:
		tile.disabled = tile.character in taken and tile.character != mine
		tile.is_mine = tile.character == mine
		tile.deal()
	_apply_page(false)


func mark(mine: int) -> void:
	for tile: CastTile in tiles:
		tile.is_mine = tile.character == mine


func describe(character: int) -> void:
	_who = character
	for old: Node in _chips.get_children():
		old.queue_free()
	for quality: Array in Cast.traits(character):
		_chips.add_child(TraitPlate.create(quality[0], quality[1]))
	queue_redraw()


func _draw() -> void:
	# The control is moved to the right in wide windows, so the wall goes past it.
	var wall := PackedVector2Array([Vector2(EDGE_TOP, 0), Vector2(size.x + 2000, 0), Vector2(size.x + 2000, size.y), Vector2(EDGE_FOOT, size.y)])
	draw_colored_polygon(Kit.moved(wall, Vector2(-9, 0)), Color(Palette.INK, 0.4))
	draw_colored_polygon(wall, Color("ab1520"))
	Kit.halftone(self, wall, Color("860d18"), PackedFloat32Array([0.0, 1.0, 1.0, 0.15]))
	for sheet: Array in [[Vector2(-16, 14), 0.012, Color("d9bd8b")], [Vector2(18, -12), -0.014, Color("e6cc9c")], [Vector2(4, 6), 0.018, Color("efdcb6")]]:
		_draw_sheet(sheet[0], sheet[1], sheet[2], false)
	_draw_sheet(Vector2.ZERO, 0.0, Palette.PAPER.lightened(0.35), true)
	_draw_title()
	_draw_fact()


func _draw_sheet(by: Vector2, lean: float, color: Color, is_first: bool) -> void:
	draw_set_transform(PAPER.get_center() + by, lean)
	var area := Rect2(-PAPER.size / 2.0, PAPER.size)
	var shape := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end])
	if is_first:
		# A torn bite at the foot.
		for tooth: int in 7:
			shape.append(Vector2(area.end.x - 36.0 - tooth * 8.0, area.end.y - (9.0 if tooth % 2 == 1 else 0.0)))
	shape.append(Vector2(area.position.x, area.end.y))
	draw_colored_polygon(Kit.moved(shape, Vector2(4, 5)), Color(Palette.INK, 0.35))
	draw_colored_polygon(shape, color)
	Kit.edge(self, shape, Palette.INK, 4.0)
	draw_set_transform(Vector2.ZERO)


func _draw_title() -> void:
	var title := "ELENCO" if _page < _open_pages() else "SZ BOYS"
	draw_set_transform(Vector2(866, 58), -0.035)
	var strip := Kit.slab(Rect2(0, -14, 232, 64), 15.0)
	draw_colored_polygon(Kit.moved(strip, Vector2(5, 7)), Palette.INK)
	draw_colored_polygon(strip, Color("b3161f"))
	Kit.edge(self, strip, Palette.INK, 4.0)
	draw_string_outline(Kit.LETTERS, Vector2(24, 36), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 52, 8, Palette.INK)
	draw_string(Kit.LETTERS, Vector2(24, 36), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Kit.CREAM)
	Icons.draw_solid(self, "sparkle", Rect2(190, 6, 24, 24), Palette.CLOCK, Palette.INK)
	draw_set_transform(Vector2.ZERO)


func _draw_fact() -> void:
	draw_rect(FACT, Color("f3e3c2"))
	draw_rect(FACT, Palette.INK, false, 3.0)
	var at := FACT.position + Vector2(18, 0)
	draw_string(Kit.LETTERS, at + Vector2(0, 34), Cast.title(_who).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fit(Kit.LETTERS, Cast.title(_who).to_upper(), 29, FACT.size.x - 36.0), Palette.INK)
	draw_string(Kit.LETTERS, at + Vector2(0, 58), Cast.motto(_who).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("b3161f"))
	draw_multiline_string(Kit.STRONG, at + Vector2(0, 81), Cast.note(_who), HORIZONTAL_ALIGNMENT_LEFT, FACT.size.x - 34.0, 17, 2, Palette.INK)
