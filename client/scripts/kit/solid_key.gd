class_name SolidKey
extends Button
## A key with body: it has a side, a shadow and goes down when pressed. GOLD is the one thing to
## do in a window, PAPER is the alternative and RED is for shouting or for what has no way back.

enum Tone { GOLD, PAPER, RED }

const TALL: Dictionary[Tone, float] = {Tone.GOLD: 82.0, Tone.PAPER: 56.0, Tone.RED: 82.0}
const SIZES: Dictionary[Tone, int] = {Tone.GOLD: 42, Tone.PAPER: 25, Tone.RED: 42}
const DEPTH: Dictionary[Tone, float] = {Tone.GOLD: 12.0, Tone.PAPER: 6.0, Tone.RED: 12.0}

var word := "":
	set(value):
		word = value
		queue_redraw()
var icon_title := ""
var tone := Tone.GOLD:
	set(value):
		tone = value
		queue_redraw()
var has_sparks := false
## Wears the holiday on its upper edge.
var is_dressed := false:
	set(value):
		is_dressed = value
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_to_group(Season.GROUP)
## For keys that choose a tab: the chosen one is gold.
var is_on := false:
	set(value):
		is_on = value
		queue_redraw()


static func create(text_: String, icon_name: String, action: Callable, tone_ := Tone.GOLD) -> SolidKey:
	var key := SolidKey.new()
	key.word = text_
	key.icon_title = icon_name
	key.tone = tone_
	key.theme_type_variation = &"BareButton"
	key.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	key.custom_minimum_size = Vector2(0, TALL[tone_])
	key.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	key.pressed.connect(action)
	MenuSounds.mark(key, &"confirm" if tone_ == Tone.GOLD else &"select")
	for change: Signal in [key.mouse_entered, key.mouse_exited, key.focus_entered, key.focus_exited, key.button_down, key.button_up]:
		change.connect(key.queue_redraw)
	return key


## The day changed.
func dress() -> void:
	queue_redraw()


## As wide as its word asks with these letters, but never more than `most`.
func hug(letters: int, tall: float, most: float) -> void:
	custom_minimum_size = Vector2(minf(Kit.wide(Kit.LETTERS, word, letters) + letters * 1.05 + 82.0, most), tall)


func _draw() -> void:
	var is_gold := tone == Tone.GOLD or is_on
	var is_red := tone == Tone.RED
	var depth := minf(DEPTH[tone], size.y * 0.13)
	var down := depth * 0.6 if button_pressed or (is_pressed() and is_hovered()) else 0.0
	var tall := size.y - depth - 4.0
	var slant := tall * 0.3
	# Cut corners, so it is not one more parallelogram.
	var face := PackedVector2Array([
		Vector2(slant + 8, 0), Vector2(size.x - 14, 0), Vector2(size.x - 2, tall * 0.24), Vector2(size.x - slant, tall), Vector2(12, tall), Vector2(0, tall * 0.76)])
	face = Kit.moved(face, Vector2(0, down))
	var base := Kit.moved(face, Vector2(0, depth - down))
	draw_colored_polygon(Kit.moved(base, Vector2(5, 5)), Color(Palette.INK, 0.35))
	draw_colored_polygon(base, (Palette.DEBT if is_red else (Palette.STRIKE if is_gold else Palette.INK)) if not disabled else Palette.INK)
	Kit.edge(self, base, Palette.INK, 4.0)
	var ground := Palette.STRIKE if is_red else (Palette.CLOCK if is_gold else Kit.CREAM)
	if disabled:
		ground = Color("b9a988")
	elif is_hovered():
		ground = Color("e8454b") if is_red else Kit.GOLD_LIGHT
	draw_colored_polygon(face, ground)
	if tone == Tone.GOLD and not disabled:
		Kit.edge(self, Kit.inside(face, 5.0), Kit.GOLD_LIGHT.lightened(0.25), 2.0)
	Kit.edge(self, face, Palette.SIGNED if has_focus(true) else Palette.INK, 4.0)
	var tallest := mini(SIZES[tone], int(size.y * 0.52))
	var side := tallest * 1.05 if not icon_title.is_empty() else 0.0
	var gap := 14.0 if side > 0.0 else 0.0
	var letters := Kit.fit(Kit.LETTERS, word, tallest, size.x - side - slant * 2.0 - (40.0 if side > 0.0 else 14.0))
	var wide := Kit.LETTERS.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var left := (size.x - wide - side - gap) / 2.0
	var ink := Kit.CREAM if is_red and not disabled else Color(Palette.INK, 0.55 if disabled else 1.0)
	if side > 0.0:
		Icons.draw_solid(self, icon_title, Rect2(left, down + (tall - side) / 2.0, side, side), ink, ground)
	draw_string(Kit.LETTERS, Vector2(left + side + gap, down + tall * 0.5 + letters * 0.35), word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ink)
	if is_dressed:
		SeasonTrim.draw(self, slant + 7.0, size.x - 13.0, down, 0.5)
	if has_sparks and not disabled:
		Kit.sparks(self, Vector2(8, 6), PI * 1.16, 26.0)
		Kit.sparks(self, Vector2(size.x - 6, size.y - 14), 0.28, 24.0)
