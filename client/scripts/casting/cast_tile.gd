class_name CastTile
extends Button
## One of the cast on the sheet: red ground, gold and a crown for mine, grey for who belongs to
## somebody else in the room. It leans and comes forward under the mouse.

## Pointed at with the mouse or the keyboard, and left.
signal looked_at(character: int)
signal looked_away

const SIDE := Vector2(140, 152)
const PLATE := 30.0

var character := 0
var is_mine := false:
	set(value):
		if value and not is_mine:
			_crown = 0.0
		is_mine = value
		queue_redraw()

var _near := 0.0
var _crown := 1.0
var _age := 0.0
var _delay := 0.0
## Kept here, because a drawing keeps no hold on its texture.
var _picture: Texture2D


static func create(of: int, delay: float) -> CastTile:
	var tile := CastTile.new()
	tile.character = of
	tile._delay = delay
	tile.custom_minimum_size = SIDE
	tile.theme_type_variation = &"BareButton"
	tile.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	tile.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	tile.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tile.texture_repeat = TEXTURE_REPEAT_ENABLED
	MenuSounds.mark(tile, &"choose")
	tile.mouse_entered.connect(func() -> void: tile.looked_at.emit(of))
	tile.mouse_exited.connect(tile.looked_away.emit)
	tile.focus_entered.connect(func() -> void:
		if tile.has_focus(true):
			tile.looked_at.emit(of))
	return tile


## Drops on the paper again, as when the screen opens.
func deal() -> void:
	_age = 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var goal := 1.0 if (is_hovered() or has_focus(true)) and not disabled else 0.0
	var is_still := is_equal_approx(_near, goal) and _age > _delay + 0.4 and not is_mine
	_near = goal if Preferences.calm else move_toward(lerpf(_near, goal, 1.0 - exp(-16.0 * delta)), goal, delta * 0.2)
	_crown = minf(_crown + delta / 0.5, 1.0)
	_age += delta
	z_index = 1 if _near > 0.05 or is_mine else 0
	if not is_still:
		queue_redraw()


func _draw() -> void:
	var fall := clampf((_age - _delay) / 0.26, 0.0, 1.0) if not Preferences.calm else 1.0
	if fall <= 0.0:
		return
	var grow := lerpf(1.35, 1.0, 1.0 - pow(1.0 - fall, 3.0)) + 0.07 * _near
	var lean := (0.1 * (1.0 - fall)) + _near * (-0.025 if character % 2 == 0 else 0.025)
	draw_set_transform(size / 2.0 - Vector2(0, 5.0 * _near), lean, Vector2.ONE * grow)
	var card := Rect2(-size / 2.0, size - Vector2(0, 8))
	var gold := is_mine
	if gold:
		var pulse := 0.5 + 0.5 * sin(_age * 3.2)
		for halo: int in 4:
			draw_rect(card.grow(5.0 + halo * 3.0 + pulse * 2.0), Color(1.0, 0.8, 0.2, 0.17), true)
	draw_rect(Rect2(card.position + Vector2(5, 7) * (1.0 + _near), card.size), Color(Palette.INK, 0.4 * fall))
	draw_rect(card, Palette.INK)
	var ground := card.grow(-4.0)
	var paint := Palette.CLOCK if gold else Color("b3161f")
	if disabled:
		paint = Color("6d6560")
	draw_rect(ground, paint)
	Kit.halftone(self, PackedVector2Array([ground.position, Vector2(ground.end.x, ground.position.y), ground.end, Vector2(ground.position.x, ground.end.y)]),
		paint.darkened(0.16), PackedFloat32Array([0.1, 0.1, 1.0, 1.0]), 7.0)
	_draw_face(ground)
	draw_rect(card.grow(-2.0), Palette.SIGNED if has_focus(true) else Palette.INK, false, 4.0)
	var plate := Kit.slab(Rect2(-58, card.end.y - PLATE + 10.0, 116, PLATE), 7.0)
	draw_colored_polygon(Kit.moved(plate, Vector2(3, 4)), Palette.INK)
	draw_colored_polygon(plate, Palette.CLOCK if gold else Kit.CREAM)
	Kit.edge(self, plate, Palette.INK, 3.0)
	var word := ("Em uso" if disabled else Cast.short_title(character)).to_upper()
	var letters := Kit.fit(Kit.LETTERS, word, 19, 94.0)
	draw_string(Kit.LETTERS, Vector2(-58, card.end.y - PLATE / 2.0 + 10.0 + letters * 0.36), word, HORIZONTAL_ALIGNMENT_CENTER, 116, letters, Palette.INK)
	if gold:
		_draw_crown(Vector2(card.end.x - 12.0, card.position.y - 4.0))
	draw_set_transform(Vector2.ZERO)


## The head stays whole and the shoulders go out of the card.
func _draw_face(ground: Rect2) -> void:
	_picture = Cast.face(character, &"smug" if _near > 0.5 else Cast.CALM, true)
	var picture := _picture
	var place := Cutout.place(picture, Rect2(ground.position + Vector2(0, 8), ground.size - Vector2(0, 8)), true)
	var seen := place.intersection(ground)
	var share := picture.get_size() / place.size
	draw_texture_rect_region(picture, seen, Rect2((seen.position - place.position) * share, seen.size * share), Color(0.5, 0.48, 0.48) if disabled else Color.WHITE)


func _draw_crown(at: Vector2) -> void:
	var drop := 1.0 if Preferences.calm else 1.0 - pow(1.0 - _crown, 2.0) * cos(_crown * 13.0)
	var points := PackedVector2Array()
	for point: Vector2 in [Vector2(-19, 12), Vector2(-22, -10), Vector2(-9, 0), Vector2(0, -16), Vector2(9, 0), Vector2(22, -10), Vector2(19, 12)]:
		points.append(at + Vector2(0, (drop - 1.0) * 60.0) + point.rotated(0.22))
	draw_colored_polygon(Kit.moved(points, Vector2(2, 4)), Palette.INK)
	draw_colored_polygon(points, Palette.CLOCK)
	Kit.edge(self, points, Palette.INK, 3.0)
