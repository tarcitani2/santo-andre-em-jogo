class_name SeasonTrim
extends RefCounted
## What the holiday leaves on the upper edge of a key or a card: snow, icing, grass, flags. It is the
## piece `borda` of the season, repeated. Its line is the edge: a little stands over it and the
## rest runs down, never as far as the words.

const PIECE := "borda"
const TILE := Vector2(128, 44)
const LINE := 26.0


static func draw(on: CanvasItem, left: float, right: float, y: float, share := 0.6) -> void:
	var picture := Season.piece(PIECE)
	if picture == null:
		return
	var step := TILE.x * share
	var x := left
	while x < right - 0.5:
		var part := minf(1.0, (right - x) / step)
		var area := Rect2(x, y - LINE * share, step * part, TILE.y * share)
		on.draw_texture_rect_region(picture, area, Rect2(Vector2.ZERO, picture.get_size() * Vector2(part, 1.0)))
		x += step
