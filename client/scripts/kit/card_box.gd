class_name CardBox
extends PanelContainer
## A sheet inside a window: cream, a line of ink and a hard shadow. What it has goes in `body`,
## from top to bottom, and it is as tall as that.

const HEAD := 42.0
const FACE := Vector2(44, 46)

var body := VBoxContainer.new()


static func create(margin := 12.0, ground := Kit.CREAM) -> CardBox:
	var card := CardBox.new()
	card.dress(margin, ground)
	return card


## What `create` does, for a sheet that has a class of its own.
func dress(margin: float, ground: Color) -> void:
	var plate := StyleBoxFlat.new()
	plate.bg_color = ground
	plate.border_color = Palette.INK
	plate.set_border_width_all(3)
	plate.set_corner_radius_all(4)
	plate.shadow_color = Color(Palette.INK, 0.45)
	plate.shadow_size = 1
	plate.shadow_offset = Vector2(4, 5)
	plate.set_content_margin_all(margin)
	add_theme_stylebox_override(&"panel", plate)
	size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 7)
	add_child(body)


## A strip of colour with a title, and a face or a drawing on its left.
func head(title: String, color: Color, icon := "", character := -1) -> CardHead:
	var strip := CardHead.create(title, color, icon, character)
	body.add_child(strip)
	return strip


func write(text: String, style: StringName = &"Label") -> Label:
	return CardBox.words(body, text, style)


## Text that breaks when it needs more than one line, in any container.
static func words(on: Control, text: String, style: StringName = &"Label") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = style
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	on.add_child(label)
	return label


## A name on the left and a value on the right.
static func row(on: Control, left: String, right: String) -> void:
	on.add_child(FactRow.create(left, right))
