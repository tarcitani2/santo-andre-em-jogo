class_name Modal
extends Overlay
## A window of the match: the frame of the kit, content that scrolls when there is too much of it
## and the keys at the foot. A window that hugs is only as tall as what it has.

const TOP := 62.0
## The title rises over the frame, so the frame sits a little under the middle.
const DROP := 24.0
const EDGE := 14.0
const TITLE_SHARE := 0.74
## Smaller than on a screen of its own, so it stays clear of what is under it.
const TITLE_SCALE := 0.82

var frame: Frame
## Where the content goes, from top to bottom.
var body := VBoxContainer.new()

var _scroll := ScrollContainer.new()
var _hugs := false
var _tallest := 0.0


static func open(on: Node, title: String, emblem: StringName, side: Vector2, hugs := false, dismissible := true) -> Modal:
	var modal := Modal.new()
	modal._build(title, emblem, side, hugs, dismissible)
	on.add_child(modal)
	return modal


func _build(title: String, emblem: StringName, side: Vector2, hugs: bool, dismissible: bool) -> void:
	_hugs = hugs
	_tallest = side.y
	can_close = dismissible
	add_child(Blur.create(0.62))
	frame = Frame.create(Frame.Look.WIDE, title, emblem, side)
	frame.has_towers = false
	frame.custom_minimum_size.y = 0.0
	frame.set_closable(dismissible)
	frame.close_pressed.connect(close)
	frame.banner.scale = Vector2.ONE * minf(TITLE_SCALE, side.x * TITLE_SHARE / frame.banner.size.x)
	frame.body.offset_top = TOP
	frame.body.add_theme_constant_override(&"separation", 14)
	add_child(frame)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	frame.body.add_child(_scroll)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 10)
	# Shadows need a little room, or the scroll would cut them.
	var room := MarginContainer.new()
	room.size_flags_horizontal = SIZE_EXPAND_FILL
	room.size_flags_vertical = SIZE_EXPAND_FILL
	for side_: StringName in [&"margin_right", &"margin_bottom"]:
		room.add_theme_constant_override(side_, 8)
	room.add_child(body)
	_scroll.add_child(room)


func _ready() -> void:
	super()
	resized.connect(_place)
	_place()
	land(frame)


func _process(_delta: float) -> void:
	if not _hugs:
		return
	# A text only knows its lines after it knows how wide it is.
	var tall := body.get_combined_minimum_size().y + 8.0 + TOP + float(Frame.ROOM[Frame.Look.WIDE][3])
	for child: Node in frame.body.get_children():
		if child != _scroll:
			tall += (child as Control).get_combined_minimum_size().y + 14.0
	tall = minf(tall, _tallest)
	if not is_equal_approx(frame.size.y, tall):
		frame.size.y = tall
		_place()


func _place() -> void:
	frame.position = (size - frame.size) / 2.0 + Vector2(0, DROP)
	frame.position.y = minf(frame.position.y, size.y - frame.size.y - EDGE)


## Sheets side by side.
func columns(gap := 18) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", gap)
	line.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(line)
	return line


## The keys at the foot, outside what scrolls. Each one is `[word, icon, action]`, plus a tone
## when it is not the paper one. The main key takes more room.
func keys(items: Array) -> Array[SolidKey]:
	var line := key_row(items)
	frame.body.add_child(line)
	var made: Array[SolidKey] = []
	made.assign(line.get_children())
	for index: int in made.size():
		if (items[index][2] as Callable) == close:
			MenuSounds.mark(made[index], &"back")
	return made


## The exact deal in words, always in sight over the keys.
func sentence() -> Label:
	var card := CardBox.create(9.0, NoteBox.GROUND)
	var label := card.write("", &"Strong")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.max_lines_visible = 2
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	frame.body.add_child(card)
	return label


static func key_row(items: Array, tall := 58.0) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 14)
	for item: Array in items:
		var tone: SolidKey.Tone = item[3] if item.size() > 3 else SolidKey.Tone.PAPER
		var key := SolidKey.create(item[0], item[1], item[2], tone)
		key.custom_minimum_size.y = tall if tone != SolidKey.Tone.PAPER else tall - 6.0
		key.size_flags_horizontal = SIZE_EXPAND_FILL
		key.size_flags_vertical = SIZE_SHRINK_CENTER
		key.size_flags_stretch_ratio = 1.0 if tone == SolidKey.Tone.PAPER else 1.5
		line.add_child(key)
	return line


## Closes the window and then does it.
func then(action: Callable) -> Callable:
	return func() -> void:
		close()
		action.call()


static func choice(items: Array, picked := Callable()) -> OptionButton:
	var made := OptionButton.new()
	made.clip_text = true
	made.fit_to_longest_item = false
	made.custom_minimum_size.y = 36.0
	made.size_flags_horizontal = SIZE_EXPAND_FILL
	Field.dress(made, 16)
	for item: Array in items:
		made.add_item(item[0], item[1])
	if picked.is_valid():
		made.item_selected.connect(picked.unbind(1))
	return made
