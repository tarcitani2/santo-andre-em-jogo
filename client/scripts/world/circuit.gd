class_name Circuit
extends RefCounted
## Shape of the loop. The frame of the screen and the street in 3D use the same cells, so the
## token on the border and the person on the pavement are always in the same place.
##
## In the frame of a space, X runs along the walk, Z points to the camera inside the loop and
## everything behind the lot grows towards negative Z.

const TILE := 2.7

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


## 0 top, 1 right, 2 bottom, 3 left. A corner belongs to the side that starts in it.
func side(index: int) -> int:
	var at := posmod(index, count)
	if at < columns - 1:
		return 0
	if at < columns + rows - 2:
		return 1
	return 2 if at < 2 * columns + rows - 3 else 3


func is_corner(index: int) -> bool:
	var at := cell(index)
	return at.x in [0, columns - 1] and at.y in [0, rows - 1]


func place(index: int) -> Transform3D:
	var at := cell(index)
	var turn := -PI / 2.0 * side(index)
	if is_corner(index):
		turn += PI / 4.0
	var origin := Vector3((at.x - (columns - 1) / 2.0) * TILE, 0.0, (at.y - (rows - 1) / 2.0) * TILE)
	return Transform3D(Basis(Vector3.UP, turn), origin)


## Half of the rectangle that goes through the middle of the spaces.
func half() -> Vector2:
	return Vector2(columns - 1, rows - 1) * TILE / 2.0


## Point of a rectangle parallel to the loop, by distance walked. Positive `inset` is inside.
func along(distance: float, inset: float) -> Vector3:
	var reach := half() - Vector2.ONE * inset
	var width := reach.x * 2.0
	var depth := reach.y * 2.0
	var left := fposmod(distance, (width + depth) * 2.0)
	if left < width:
		return Vector3(-reach.x + left, 0.0, -reach.y)
	left -= width
	if left < depth:
		return Vector3(reach.x, 0.0, -reach.y + left)
	left -= depth
	if left < width:
		return Vector3(reach.x - left, 0.0, reach.y)
	return Vector3(-reach.x, 0.0, reach.y - (left - width))


func length(inset: float) -> float:
	var reach := half() - Vector2.ONE * inset
	return (reach.x + reach.y) * 4.0
