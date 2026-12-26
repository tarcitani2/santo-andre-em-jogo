class_name VerbKey
extends Button
## A line of the first menu: a drawing and large letters. The rank says how much it matters:
## one first thing to do on yellow, a second one on cream and the rest straight on the black.

enum Rank { FIRST, SECOND, MINOR }

const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")
const HEIGHT: Array[float] = [86.0, 78.0, 43.0]
const SIZES: Array[int] = [40, 36, 27]
const ICONS: Array[float] = [46.0, 48.0, 33.0]
const SLANT := 20.0

var word := ""
var icon_title := ""
var rank := Rank.MINOR
## Draws the line that separates it from the next one.
var has_line := true
## Stays lit while what it opened is on the screen.
var is_open := false
## A word on a red slab, for what was not seen yet.
var badge := "":
	set(value):
		badge = value
		queue_redraw()

var _reach := 0.0


static func create(text_: String, icon_name: String, action: Callable, rank_ := Rank.MINOR) -> VerbKey:
	var key := VerbKey.new()
	key.word = text_
	key.icon_title = icon_name
	key.rank = rank_
	key.theme_type_variation = &"BareButton"
	key.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	key.custom_minimum_size = Vector2(300, HEIGHT[rank_])
	key.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	key.pressed.connect(action)
	# The outline follows the slab, so it is drawn with it.
	key.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	key.focus_entered.connect(key.queue_redraw)
	key.focus_exited.connect(key.queue_redraw)
	key.add_to_group(Season.GROUP)
	return key


## The day changed.
func dress() -> void:
	queue_redraw()


func _process(delta: float) -> void:
	var goal := 1.0 if is_hovered() or has_focus(true) or is_open else 0.0
	if not is_equal_approx(_reach, goal):
		_reach = goal if Preferences.calm else move_toward(_reach, goal, delta * 9.0)
		queue_redraw()


func _draw() -> void:
	var is_minor := rank == Rank.MINOR
	var tall := size.y - (3.0 if is_minor else 14.0)
	var lit := Palette.PAPER if rank == Rank.FIRST else Palette.CLOCK
	var ground := Palette.INK.lerp(lit, _reach) if is_minor else (Palette.CLOCK if rank == Rank.FIRST else Palette.PAPER).lerp(lit, _reach)
	var ink := Palette.PAPER.lerp(Palette.INK, _reach) if is_minor else Palette.INK
	var push := 8.0 * _reach
	var top := 4.0 if is_minor else 0.0
	var slab := PackedVector2Array([Vector2(SLANT, top), Vector2(size.x, top), Vector2(size.x - SLANT, tall), Vector2(0, tall)])
	if not is_minor or _reach > 0.0:
		draw_colored_polygon(slab, ground)
	if has_focus(true):
		draw_polyline(slab + PackedVector2Array([slab[0], slab[1]]), Palette.SIGNED, 4.0, true)
	if is_minor and has_line:
		draw_line(Vector2(8, size.y - 1), Vector2(size.x - 14, size.y - 1), Color(Palette.PAPER, 0.32), 2.0)
	var side := ICONS[rank]
	Icons.draw_solid(self, icon_title, Rect2(Vector2(62.0 + push - side / 2.0, (tall - side) / 2.0 + (1.0 if is_minor else 0.0)), Vector2(side, side)), ink, ground)
	draw_string(LETTERS, Vector2(112.0 + push, tall * 0.5 + SIZES[rank] * 0.36), word, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZES[rank], ink)
	if rank == Rank.FIRST:
		var at := Vector2(size.x - 48.0 + push * 0.6, tall / 2.0)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-9, -14), at + Vector2(9, 0), at + Vector2(-9, 14)]), ink)
	if not badge.is_empty():
		var left := 126.0 + push + Kit.wide(LETTERS, word, SIZES[rank])
		var wide := Kit.wide(Kit.UPRIGHT, badge, 15) + 22.0
		draw_colored_polygon(Kit.slab(Rect2(left, tall / 2.0 - 10.0, wide, 23), 6.0), Palette.STRIKE)
		draw_string(Kit.UPRIGHT, Vector2(left, tall / 2.0 + 7.0), badge, HORIZONTAL_ALIGNMENT_CENTER, wide, 15, Kit.CREAM)
	if not is_minor:
		SeasonTrim.draw(self, SLANT - 2.0, size.x, 0.0, 0.8 if rank == Rank.FIRST else 0.62)
