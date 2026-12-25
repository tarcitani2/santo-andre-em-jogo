class_name PersonKey
extends Button
## Chooses somebody: the face and the name on a slab. Gold means chosen.

const TALL := 46.0
const FACE := 42.0

var is_on := false:
	set(value):
		is_on = value
		queue_redraw()
var _word := ""


static func create(text_: String, character: int, action: Callable) -> PersonKey:
	var key := PersonKey.new()
	key._word = text_.to_upper()
	key.theme_type_variation = &"BareButton"
	key.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	key.custom_minimum_size.y = TALL
	key.size_flags_horizontal = SIZE_EXPAND_FILL
	key.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	key.pressed.connect(action)
	MenuSounds.mark(key, &"choose")
	var face := Portrait.create(character, Vector2(FACE, TALL - 6.0))
	face.slant = 7.0
	face.size = face.custom_minimum_size
	key.add_child(face)
	for change: Signal in [key.mouse_entered, key.mouse_exited, key.focus_entered, key.focus_exited]:
		change.connect(key.queue_redraw)
	return key


func _draw() -> void:
	(get_child(0) as Portrait).faded = disabled
	var ground := Palette.CLOCK if is_on else (Kit.GOLD_LIGHT if is_hovered() and not disabled else Kit.CREAM)
	if disabled:
		ground = Color("d5c4a2")
	var slab := Kit.slab(Rect2(0, 0, size.x - 4.0, TALL - 6.0), 7.0)
	Kit.plate(self, slab, ground, 3.0, Vector2(3, 5))
	if has_focus(true):
		Kit.edge(self, slab, Palette.SIGNED, 4.0)
	var room := size.x - FACE - 22.0
	var letters := Kit.fit(Kit.UPRIGHT, _word, 19, room)
	draw_string(Kit.UPRIGHT, Vector2(FACE + 9.0, (TALL - 6.0) * 0.5 + letters * 0.36), _word, HORIZONTAL_ALIGNMENT_LEFT, room, letters, Color(Palette.INK, 0.55 if disabled else 1.0))
