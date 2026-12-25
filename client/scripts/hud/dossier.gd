class_name Dossier
extends MarginContainer
## The paper of the match: a pile of sheets with the title on a leaning slab over the top edge.
## What is read goes from the top down, the keys sit together at the lower end and the number that
## matters is at the foot. When there is too much the picture leaves, and if that is not enough
## all but that number scrolls.

const HEAD := 52.0
const HEAD_LETTERS := 25
## The sheet starts at the middle of the slab.
const TOP := 26.0
const SIDE := 17
## Room for the hard shadows, or the scroll would cut them.
const SHADOW := 6
const KEY_TALL: Dictionary[SolidKey.Tone, float] = {SolidKey.Tone.GOLD: 56.0, SolidKey.Tone.PAPER: 44.0, SolidKey.Tone.RED: 48.0}
## New keys that take the place of others do not listen during this time.
const QUIET_MS := 350

var tab_text := "":
	set(value):
		tab_text = value
		queue_redraw()
var tab_note := "":
	set(value):
		tab_note = value
		queue_redraw()
var tab_color := Palette.CLOCK:
	set(value):
		tab_color = value
		queue_redraw()

var _body := VBoxContainer.new()
var _keys := VBoxContainer.new()
var _foot := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _spare: Control
## This subject has already shown that it needs the room of the picture.
var _is_tight := false
var _subject := ""
var _quiet_until_ms := 0


func _init() -> void:
	texture_repeat = TEXTURE_REPEAT_ENABLED
	add_theme_constant_override(&"margin_left", SIDE)
	add_theme_constant_override(&"margin_right", SIDE + 1)
	add_theme_constant_override(&"margin_top", int(HEAD) + 12)
	add_theme_constant_override(&"margin_bottom", 22)
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override(&"separation", 8)
	add_child(pile)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	pile.add_child(_scroll)
	pile.add_child(_foot)
	var room := MarginContainer.new()
	room.size_flags_horizontal = SIZE_EXPAND_FILL
	room.size_flags_vertical = SIZE_EXPAND_FILL
	room.add_theme_constant_override(&"margin_right", SHADOW)
	_scroll.add_child(room)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	room.add_child(column)
	column.add_child(_body)
	column.add_child(_keys)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 9)
	_keys.add_theme_constant_override(&"separation", 5)


## A clean sheet about something. The same subject may be written again without a pause.
func start(subject: String) -> void:
	for part: Control in [_body, _keys, _foot]:
		for child: Node in part.get_children():
			part.remove_child(child)
			child.queue_free()
	_spare = null
	if subject != _subject:
		_subject = subject
		_is_tight = false
		_quiet_until_ms = Time.get_ticks_msec() + QUIET_MS


## This part gives its room away when not everything fits.
func spare(node: Control) -> void:
	_spare = node
	node.visible = not _is_tight


func _process(_delta: float) -> void:
	# A text only knows its lines after it knows how wide it is.
	if _spare != null and not _is_tight and _scroll.get_v_scroll_bar().visible:
		_is_tight = true
		_spare.hide()


## The sheet has just come under the mouse.
func hush() -> void:
	_quiet_until_ms = Time.get_ticks_msec() + QUIET_MS


func is_quiet() -> bool:
	return Time.get_ticks_msec() < _quiet_until_ms


func put(node: Control) -> Control:
	_body.add_child(node)
	return node


func write(text: String, style: StringName = &"Label") -> Label:
	return CardBox.words(_body, text, style)


func row(left: String, right: String) -> void:
	put(FactRow.create(left, right))


## A few words right above the keys, about what they do.
func remark(text: String) -> void:
	CardBox.words(_keys, text, &"Small")


func button(text: String, icon: String, action: Callable, tone := SolidKey.Tone.PAPER, enabled := true) -> void:
	_keys.add_child(key(text, icon, action, tone, enabled))


## A key to put anywhere on the sheet. It is deaf while the sheet is new.
func key(text: String, icon: String, action: Callable, tone := SolidKey.Tone.PAPER, enabled := true) -> SolidKey:
	var made := SolidKey.create(text, icon, func() -> void:
		if not is_quiet():
			action.call(), tone)
	made.custom_minimum_size.y = KEY_TALL[tone]
	made.disabled = not enabled
	return made


## The number that matters, always at the foot of the sheet.
func note(label: String, value: String, icon_name: String) -> void:
	_foot.add_child(NoteBox.create(label, value, icon_name))


func _draw() -> void:
	var sheet := Rect2(3, TOP, size.x - 14.0, size.y - TOP - 12.0)
	for under: Vector3 in [Vector3(9, 9, 0.012), Vector3(4, 5, -0.008)]:
		draw_set_transform(sheet.get_center() + Vector2(under.x, under.y), under.z)
		Kit.plate(self, Kit.box(Rect2(-sheet.size / 2.0, sheet.size)), Color("e7d3ab"), 2.5, Vector2(2, 3))
	draw_set_transform(Vector2.ZERO)
	Kit.plate(self, Kit.box(sheet), Kit.CREAM, 3.0, Vector2(3, 4))
	_draw_head()


func _draw_head() -> void:
	var title := tab_text.to_upper()
	var note_ := tab_note.to_upper()
	var gap := 32.0 if not note_.is_empty() else 0.0
	var letters := HEAD_LETTERS
	while letters > 13 and Kit.wide(Kit.UPRIGHT, title, letters) + Kit.wide(Kit.UPRIGHT, note_, letters) + gap > size.x - 56.0:
		letters -= 1
	var title_wide := Kit.wide(Kit.UPRIGHT, title, letters)
	var wide := minf(maxf(title_wide + Kit.wide(Kit.UPRIGHT, note_, letters) + gap + 50.0, size.x * 0.72), size.x - 4.0)
	var slab := Kit.slab(Rect2(-4, 0, wide, HEAD - 4.0), 12.0)
	Kit.plate(self, slab, tab_color)
	Kit.halftone(self, Kit.inside(slab, 2.0), Palette.INK, PackedFloat32Array([0.0, 0.16, 0.26, 0.0]), 5.0)
	var is_light := tab_color.get_luminance() > 0.4
	var ink := Palette.INK if is_light else Kit.CREAM
	var base := Vector2(20, HEAD / 2.0 - 2.0 + letters * 0.36)
	for word: Array in [[title, 0.0], [note_, title_wide + gap]]:
		if not is_light:
			draw_string_outline(Kit.UPRIGHT, base + Vector2(float(word[1]) + 1.5, 1.5), word[0], HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 6, Palette.INK)
		draw_string(Kit.UPRIGHT, base + Vector2(word[1], 0), word[0], HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ink)
	if gap > 0.0:
		draw_rect(Rect2(base.x + title_wide + gap / 2.0 - 1.5, 11, 3, HEAD - 26.0), Palette.INK if is_light else Palette.CLOCK)
