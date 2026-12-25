class_name FactRow
extends HBoxContainer
## A name on the left, what it is worth on the right and a thin line under them. A long name
## goes to the next line, so nothing is ever cut.


static func create(left: String, right: String) -> FactRow:
	var value := Label.new()
	value.text = right
	value.theme_type_variation = &"Strong"
	return holding(left, value)


## Anything may stand in the place of the value.
static func holding(left: String, right: Control) -> FactRow:
	var row := FactRow.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	CardBox.words(row, left).size_flags_vertical = SIZE_SHRINK_BEGIN
	right.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(right)
	return row


func _draw() -> void:
	draw_line(Vector2(0, size.y + 2.0), Vector2(size.x, size.y + 2.0), Color("b98d63", 0.55), 1.5)
