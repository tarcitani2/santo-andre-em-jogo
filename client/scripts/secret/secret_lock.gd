class_name SecretLock
extends SecretAct
## The quiet part: a key falls in the dark, enters a lock and turns. When it does, the dark
## itself opens in two like a door.

const FALL := 8.0
const HEARTS: Array[float] = [9.0, 10.0]
const ENTERS := 10.5
const TURNS := 11.0
const OPENS := 12.0
const OPEN := 12.75
## Where the crack of light runs, from the top to the foot, in shares of the height.
const CRACK: Array[float] = [0.0, 0.026, -0.02, 0.034, -0.012, 0.0, 0.0, 0.02, -0.03, 0.022, 0.0]


func _draw() -> void:
	if beat < SecretShatter.GONE or beat > OPEN:
		return
	var middle := size / 2.0 + tremble(since(TURNS), 14.0 * unit())
	var apart := pow(share(OPENS, OPEN), 2.0) * (size.x / 2.0 + 260.0 * unit())
	for side: float in [-1.0, 1.0]:
		_draw_door(middle, side, apart)
	if beat >= OPENS:
		return
	_draw_glow(middle)
	_draw_light(middle)
	for index: int in HEARTS.size():
		_draw_heart(middle, since(HEARTS[index]), index)
	var plate := land(share(HEARTS[0] - 0.1, HEARTS[0] + 0.45))
	if beat >= HEARTS[0] - 0.1:
		_draw_plate(middle, plate * (1.0 + _throb() * 0.05))
	_draw_falling_key(middle)
	if beat >= TURNS:
		var age := since(TURNS)
		var grow := (1.0 + 1.4 * exp(-age * 17.0)) * unit()
		var at := middle + Vector2(300, -205) * unit()
		star(self, at, 178.0 * grow, 11, 0.3, Palette.INK)
		star(self, at, 164.0 * grow, 11, 0.3, Palette.STRIKE)
		shout(self, "CLACK!", at, 104.0 * unit(), -0.12, grow / unit(), Kit.CREAM, Palette.INK, 0.05)


func _throb() -> float:
	var most := 0.0
	for when: float in HEARTS:
		if beat >= when:
			most = maxf(most, exp(-since(when) * 7.0))
	return most


func _crack(middle: Vector2) -> PackedVector2Array:
	var line := PackedVector2Array()
	for step: int in CRACK.size():
		line.append(Vector2(middle.x + CRACK[step] * size.y, size.y * step / (CRACK.size() - 1.0)))
	return line


func _draw_door(middle: Vector2, side: float, apart: float) -> void:
	var shape := _crack(middle)
	shape.append(Vector2(side * 4000.0, size.y))
	shape.append(Vector2(side * 4000.0, 0))
	draw_set_transform(Vector2(side * apart, 0), side * apart / size.x * 0.12)
	draw_colored_polygon(shape, Palette.INK)
	if beat >= OPENS:
		var edge := _crack(middle)
		draw_polyline(edge, Kit.CREAM, 9.0 * unit(), true)
		draw_polyline(Kit.moved(edge, Vector2(side * 12.0 * unit(), 0)), Palette.CLOCK, 9.0 * unit(), true)
	draw_set_transform(Vector2.ZERO)


## The dark is not empty: dots of light breathe around the lock, and dust hangs in the air.
func _draw_glow(middle: Vector2) -> void:
	var here := share(HEARTS[0] - 0.6, HEARTS[0] + 0.6)
	var strong := (0.32 + 0.55 * _throb() + 0.9 * share(TURNS, TURNS + 0.3)) * here
	var pitch := 26.0 * unit()
	var reach := (330.0 + 90.0 * _throb() + 330.0 * share(TURNS, OPENS)) * unit()
	var steps := int(reach / pitch) + 1
	for row: int in range(-steps, steps + 1):
		for column: int in range(-steps, steps + 1):
			var off := Vector2(column + (0.5 if row % 2 != 0 else 0.0), row * 0.87) * pitch
			var near := 1.0 - off.length() / reach
			if near > 0.02:
				draw_circle(middle + off, pitch * 0.46 * minf(near * 1.25, 1.0) * minf(strong + 0.25 * near, 1.0), Color(Palette.DEBT.lerp(Palette.CLOCK, clampf(near * strong * 1.2, 0.0, 1.0)), here))
	for speck: int in 46:
		var luck := Vector2(fposmod(speck * 0.618034, 1.0), fposmod(speck * 0.414214, 1.0))
		var at := Vector2(luck.x * size.x + 30.0 * sin(beat * 0.6 + speck), fposmod(luck.y + beat * 0.014, 1.0) * size.y)
		draw_circle(at, (1.0 + 2.4 * luck.y) * unit(), Color(Kit.CREAM, 0.1 + 0.25 * luck.x))


## Light comes through as soon as the lock turns.
func _draw_light(middle: Vector2) -> void:
	var out := share(TURNS, TURNS + 0.45)
	if out <= 0.0:
		return
	var line := _crack(middle)
	var seen := PackedVector2Array()
	for point: Vector2 in line:
		var off := absf(point.y / size.y - 0.5) * 2.0
		if off <= out + 0.02:
			seen.append(point)
	if seen.size() < 2:
		return
	var wide := (4.0 + 30.0 * pow(share(TURNS + 0.5, OPENS), 3.0)) * unit()
	for glow: int in range(12, 0, -1):
		draw_polyline(seen, Color(Palette.CLOCK, 0.075), wide * (1.0 + glow * 0.75), true)
	draw_polyline(seen, Color.WHITE, wide, true)


func _draw_heart(middle: Vector2, age: float, index: int) -> void:
	if age < 0.0 or age > 0.75:
		return
	var out := 1.0 - pow(1.0 - age / 0.75, 3.0)
	draw_arc(middle, (110.0 + 420.0 * out) * unit(), 0.0, TAU, 96, Color(Palette.STRIKE, 0.85 * (1.0 - out)), 16.0 * (1.0 - out) * unit() + 1.0, true)
	var side := -1.0 if index == 0 else 1.0
	var letters := 54.0 * unit()
	var at := middle + Vector2(side * 255.0, 118.0 * side) * unit()
	draw_string(Kit.LETTERS, at + Vector2(-Kit.wide(Kit.LETTERS, "TUM", int(letters)) / 2.0, letters * 0.36), "TUM", HORIZONTAL_ALIGNMENT_LEFT, -1, int(letters), Color(Kit.CREAM, 1.0 - out))


func _draw_plate(middle: Vector2, grow: float) -> void:
	var tall := 205.0 * unit() * grow
	var shape := PackedVector2Array()
	for step: int in 24:
		var way := Vector2.from_angle(TAU * step / 24.0)
		shape.append(middle + Vector2(way.x * 0.62, way.y) * tall)
	Kit.plate(self, shape, Kit.GOLD_DARK, 9.0 * unit(), Vector2(8, 10) * unit())
	draw_colored_polygon(Kit.inside(shape, 13.0 * unit()), Palette.CLOCK)
	for end: float in [-1.0, 1.0]:
		draw_circle(middle + Vector2(0, end * tall * 0.78), tall * 0.07, Palette.INK)
	var turned := land(share(TURNS, TURNS + 0.3)) * PI / 2.0
	var hole := Transform2D(turned, middle)
	draw_circle(middle, tall * 0.2, Palette.INK)
	draw_colored_polygon(hole * PackedVector2Array([Vector2(-0.09, 0.05) * tall, Vector2(0.09, 0.05) * tall, Vector2(0.16, 0.5) * tall, Vector2(-0.16, 0.5) * tall]), Palette.INK)


## Slow and spinning while it falls, and then one straight blow into the lock.
func _draw_falling_key(middle: Vector2) -> void:
	if beat < FALL:
		return
	var long := 250.0 * unit()
	if beat < ENTERS:
		var part := share(FALL, ENTERS)
		var at := Vector2(middle.x, lerpf(-0.2, 0.12, 1.0 - pow(1.0 - part, 1.6)) * size.y)
		var turn := 0.6 + part * TAU * 1.35
		for ghost: int in [3, 2, 1]:
			draw_circle(at - Vector2(0, ghost * 34.0 * unit()), (13.0 - ghost * 3.0) * unit(), Color(Palette.CLOCK, 0.16))
		draw_key(self, Transform2D(turn, Vector2(1.0, 0.35 + 0.65 * absf(cos(part * TAU * 1.5))), 0.0, at) * Transform2D(0.0, Vector2(-long * 0.42, 0)), long)
		var gleam := maxf(0.0, sin(part * TAU * 3.0)) * 34.0 * unit()
		star(self, at + Vector2.from_angle(turn) * -long * 0.42, gleam, 4, 0.0, Color.WHITE, 0.16)
		return
	var enters := pow(share(ENTERS, ENTERS + 0.22), 2.0)
	var turned := land(share(TURNS, TURNS + 0.3)) * PI / 2.0
	var top := lerpf(0.12 * size.y, middle.y - long * 0.62, enters)
	# The ring goes round with the lock, and the teeth are already inside.
	var head := middle + Vector2(0, top - middle.y).rotated(turned)
	var seen := lerpf(1.0, 0.62, enters)
	draw_key(self, Transform2D(PI / 2.0 + turned, Vector2(seen, 1.0), 0.0, head), long)
	if beat >= TURNS:
		var age := since(TURNS)
		for spark: int in 14:
			var way := Vector2.from_angle(TAU * spark / 14.0 + 0.2 * sin(spark * 3.0))
			var near := middle + way * (150.0 + 900.0 * age) * unit()
			var far := near + way * 90.0 * unit() * exp(-age * 5.0)
			draw_line(near, far, Color(Palette.CLOCK, clampf(1.0 - age * 2.4, 0.0, 1.0)), 9.0 * unit(), true)
