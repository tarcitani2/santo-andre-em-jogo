class_name LevelDots
extends Control
## How far something has gone: one slab for each level, gold for those already there.

const SIDE := Vector2(28, 13)

var _level := 0
var _most := 3


static func create(level: int, most: int) -> LevelDots:
	var dots := LevelDots.new()
	dots._level = level
	dots._most = most
	dots.custom_minimum_size = Vector2((SIDE.x + 5.0) * most, SIDE.y + 3.0)
	dots.size_flags_vertical = SIZE_SHRINK_CENTER
	dots.mouse_filter = MOUSE_FILTER_IGNORE
	return dots


func _draw() -> void:
	for index: int in _most:
		var slab := Kit.slab(Rect2(Vector2(index * (SIDE.x + 5.0), 1), SIDE), 5.0)
		draw_colored_polygon(slab, Palette.CLOCK if index < _level else Color("ddcfb4"))
		Kit.edge(self, slab, Palette.INK, 2.0)
