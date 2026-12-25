class_name Backdrop
extends Control
## Behind the menus: the poster of the city. Torn red paper and Santo André in black, with the
## clock tower of the Paço. Painted once for each size of the window.

const RED := Color("a81d2b")
const DARK_RED := Color("7c1522")
const FAR := Color("4d0f1a")
const STONE := Color("d9a94e")


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), RED)
	var middle := size * Vector2(0.5, 0.55)
	for shard: int in 15:
		var angle := TAU * shard / 15.0 + 0.16 * sin(shard * 7.7)
		var wide := 0.07 + 0.08 * absf(sin(shard * 3.3))
		var root := middle + Vector2.from_angle(angle) * size.y * (0.2 + 0.18 * absf(sin(shard * 5.1)))
		draw_colored_polygon(PackedVector2Array([root, middle + Vector2.from_angle(angle - wide) * size.x, middle + Vector2.from_angle(angle + wide) * size.x]), DARK_RED)
	var random := RandomNumberGenerator.new()
	random.seed = 1553
	_draw_towers(random, 0.8, 0.26, FAR, 0.0)
	_draw_paco()
	_draw_towers(random, 0.98, 0.26, Palette.INK, 0.16)


func _draw_towers(random: RandomNumberGenerator, base: float, tall: float, color: Color, lit: float) -> void:
	var x := -20.0
	while x < size.x:
		var wide := random.randf_range(0.04, 0.08) * size.x
		var top := size.y * (base - random.randf_range(0.3, 1.0) * tall)
		draw_rect(Rect2(x, top, wide, size.y - top), color)
		if random.randf() < 0.4:
			draw_rect(Rect2(x + wide * 0.25, top - size.y * 0.03, wide * 0.4, size.y * 0.03), color)
		for row: int in int((size.y - top) / 22.0):
			for column: int in int((wide - 12.0) / 16.0):
				if random.randf() < lit:
					draw_rect(Rect2(x + 9 + column * 16, top + 12 + row * 22, 7, 10), STONE)
		x += wide + random.randf_range(-4.0, 8.0)


## The tower with the clock, so the city is this one.
func _draw_paco() -> void:
	var at := Vector2(size.x * 0.915, size.y * 0.44)
	var wide := size.x * 0.036
	draw_rect(Rect2(at + Vector2(wide, 0), Vector2(wide * 0.4, size.y)), Palette.INK)
	draw_rect(Rect2(at, Vector2(wide, size.y)), STONE)
	draw_rect(Rect2(at + Vector2(-5, -11), Vector2(wide * 1.4 + 10, 11)), Palette.INK)
	draw_colored_polygon(PackedVector2Array([at + Vector2(wide * 0.6, -11), at + Vector2(wide * 0.7, -52), at + Vector2(wide * 0.8, -11)]), Palette.INK)
	var clock := at + Vector2(wide / 2.0, wide * 0.72)
	draw_circle(clock, wide * 0.36, Palette.INK, true, -1.0, true)
	draw_circle(clock, wide * 0.28, Palette.PAPER, true, -1.0, true)
	draw_line(clock, clock + Vector2(0, -wide * 0.22), Palette.INK, 3.0)
	draw_line(clock, clock + Vector2(wide * 0.16, 0), Palette.INK, 3.0)
	for slot: int in 3:
		draw_rect(Rect2(at + Vector2(wide * (0.24 + slot * 0.2), wide * 1.4), Vector2(3, size.y)), Color(Palette.INK, 0.7))
