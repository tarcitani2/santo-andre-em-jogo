class_name MoneyField
extends HBoxContainer
## An amount in thousands: type it, or add to it with the keys.

const TALL := 38.0
const CENTS_PER_THOUSAND := 100_000

var box := SpinBox.new()


static func create(thousands: int, steps: Array[int] = [50, 100]) -> MoneyField:
	var field := MoneyField.new()
	field.add_theme_constant_override(&"separation", 6)
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	var box_ := field.box
	box_.max_value = 1e9
	box_.step = 10
	box_.custom_arrow_step = 10
	box_.prefix = "R$"
	box_.suffix = "mil"
	box_.value = thousands
	box_.size_flags_horizontal = SIZE_EXPAND_FILL
	box_.custom_minimum_size.y = TALL
	Field.dress(box_.get_line_edit(), 18)
	field.add_child(box_)
	for step: int in steps:
		var more := SolidKey.create("+%d" % step, "", func() -> void: box_.value += step, SolidKey.Tone.PAPER)
		more.custom_minimum_size = Vector2(66, TALL + 4.0)
		more.tooltip_text = "Mais R$ %d mil" % step
		field.add_child(more)
	return field


func cents() -> int:
	return int(box.value) * CENTS_PER_THOUSAND
