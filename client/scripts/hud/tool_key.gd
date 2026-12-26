class_name ToolKey
extends Button
## A leaning key with a drawing, a word and sometimes a number that asks for attention. Gold
## while there is nothing more important to press, cream when there is.

const TALL := 50.0
const LETTERS := 21
const SLANT := 12.0
const STACKED_LETTERS := 16

var word := ""
## The drawing over the word, for where there is little width.
var _is_stacked := false
var _letters := LETTERS
var icon_title := ""
var badge := 0:
	set(value):
		badge = value
		queue_redraw()
var is_lit := true:
	set(value):
		is_lit = value
		queue_redraw()


static func create(icon_name: String, word_: String, action: Callable) -> ToolKey:
	var key := ToolKey.new()
	key.icon_title = icon_name
	key.word = word_.to_upper()
	key.theme_type_variation = &"BareButton"
	key.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	key.custom_minimum_size = Vector2(Kit.wide(Kit.UPRIGHT, key.word, LETTERS) + 76.0, TALL + 7.0)
	key.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	key.pressed.connect(action)
	for change: Signal in [key.mouse_entered, key.mouse_exited, key.focus_entered, key.focus_exited, key.button_down, key.button_up]:
		change.connect(key.queue_redraw)
	key.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	key.add_to_group(Season.GROUP)
	return key


## The day changed.
func dress() -> void:
	queue_redraw()


## The largest letters that this key could have with this width.
func letters_in(wide: float, is_stacked: bool) -> int:
	return Kit.fit(Kit.UPRIGHT, word, STACKED_LETTERS, wide - 5.0 - SLANT * 2.0) if is_stacked else Kit.fit(Kit.UPRIGHT, word, LETTERS, wide - 5.0 - 54.0 - SLANT)


## As wide as this, or as the word asks with zero.
func fit_in(wide: float, is_stacked: bool, letters := LETTERS) -> void:
	_is_stacked = is_stacked
	_letters = letters
	custom_minimum_size.x = wide if wide > 0.0 else Kit.wide(Kit.UPRIGHT, word, LETTERS) + 76.0
	tooltip_text = word.capitalize() if is_stacked else ""
	queue_redraw()


func _draw() -> void:
	var down := Vector2(3, 4) if is_pressed() and is_hovered() else Vector2.ZERO
	var slab := Kit.slab(Rect2(0, 0, size.x - 5.0, TALL), SLANT)
	draw_colored_polygon(Kit.moved(slab, Vector2(5, 6)), Palette.INK)
	slab = Kit.moved(slab, down)
	var ground := Palette.CLOCK if is_lit else Kit.CREAM
	if disabled:
		ground = Color("b9a988")
	elif is_hovered():
		ground = Kit.GOLD_LIGHT
	draw_colored_polygon(slab, ground)
	Kit.edge(self, Kit.inside(slab, 4.0), ground.lightened(0.45), 1.5)
	Kit.edge(self, slab, Palette.SIGNED if has_focus(true) else Palette.INK, 3.0)
	if _is_stacked:
		var wide := size.x - 5.0
		Icons.draw_solid(self, icon_title, Rect2(Vector2(wide / 2.0 - 10.0, 6) + down, Vector2(21, 21)), Palette.INK, ground)
		draw_string(Kit.UPRIGHT, Vector2(0, TALL - 8.0) + down, word, HORIZONTAL_ALIGNMENT_CENTER, wide, _letters, Palette.INK)
	else:
		Icons.draw_solid(self, icon_title, Rect2(Vector2(21, 12) + down, Vector2(26, 26)), Palette.INK, ground)
		draw_string(Kit.UPRIGHT, Vector2(54, TALL / 2.0 + _letters * 0.36) + down, word, HORIZONTAL_ALIGNMENT_LEFT, -1, _letters, Palette.INK)
	SeasonTrim.draw(self, SLANT + down.x, size.x - 6.0 + down.x, down.y, 0.32 if _is_stacked else 0.42)
	if badge > 0:
		var tag := Kit.slab(Rect2(size.x - 31.0, -8, 28, 24), 5.0)
		Kit.plate(self, tag, Palette.STRIKE, 2.5, Vector2(2, 3))
		draw_string(Kit.UPRIGHT, Vector2(size.x - 31.0, 10), str(mini(badge, 99)), HORIZONTAL_ALIGNMENT_CENTER, 28, 17, Kit.CREAM)
