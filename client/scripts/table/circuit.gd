class_name Circuit
extends RefCounted
## Shape of the loop: which column and row of the board each space takes.

var columns: int
var rows: int
var count: int


func _init(columns_: int, rows_: int) -> void:
	columns = columns_
	rows = rows_
	count = 2 * (columns + rows) - 4


## Column and row, clockwise from the top left corner.
func cell(index: int) -> Vector2i:
	var at := posmod(index, count)
	if at < columns:
		return Vector2i(at, 0)
	at -= columns - 1
	if at < rows:
		return Vector2i(columns - 1, at)
	at -= rows - 1
	if at < columns:
		return Vector2i(columns - 1 - at, rows - 1)
	return Vector2i(0, rows - 1 - (at - columns + 1))
