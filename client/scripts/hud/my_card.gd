class_name MyCard
extends SeatCard
## My place at the table: the same card as everybody else, always large, over the money that only
## this computer sees. Gains and losses burst in comic style with distinct sounds.

const MONEY_TOP := 82.0
const WHOLE := 144.0
const CHANGE_SECONDS := 3.2
const BIG_CHANGE := 500_000_00
const MEDIUM_CHANGE := 100_000_00
const ACCUMULATE_WINDOW := 0.8
const GAIN_DEEP := Color("1f7f5f")
const GAIN_MINT := Color("9ce6c9")
const GAIN_TEXT_UPPER := Color("e8fff5")
const GAIN_TEXT_LOWER := Color("35c98e")
const LOSS_CORAL := Color("f7a19a")
const LOSS_TEXT_UPPER := Color("ffe8e4")
const LOSS_TEXT_LOWER := Color("e63946")

var _cash := 0
var _shown := 0.0
var _worth := 0
var _started := false
var _change := 0
var _left := 0.0
var _age := 0.0
var _pulse := 0.0
var _big := false
var _particles: Array[Dictionary] = []
var _amount := GildedText.create(30)
## Its key opens the list of what I owe.
var debt_tab := DebtTab.new()


func _init() -> void:
	super()
	add_child(_amount)
	add_child(debt_tab)
	# Keep the overlay above both the portrait and the gilded cash number.
	move_child(_front, -1)
	resized.connect(_make_room)


func _ready() -> void:
	_make_room()


func start(data: MatchData) -> void:
	setup(data, data.me)
	_started = true
	_cash = data.my_cash()
	_shown = _cash
	_worth = data.my_worth()
	_change = 0
	_left = 0.0
	_age = 0.0
	_pulse = 0.0
	_big = false
	_particles.clear()
	_reset_amount_look()
	_write()


func refresh(data: MatchData) -> void:
	_worth = data.my_worth()
	debt_tab.owe(data.my_debt())
	if _started and data.my_cash() != _cash:
		var diff := data.my_cash() - _cash
		_cash = data.my_cash()
		_on_cash_changed(diff)
	_write()
	super(data)


func _on_cash_changed(diff: int) -> void:
	if _left > 0.0 and _age < ACCUMULATE_WINDOW and (_change > 0) == (diff > 0):
		_change += diff
	else:
		_change = diff
	var magnitude := absi(diff)
	_big = absi(_change) >= BIG_CHANGE
	_left = CHANGE_SECONDS + (0.4 if _big else 0.0)
	_age = 0.0
	_pulse = 1.0
	var gained := diff > 0
	var pitch := 0.95 if magnitude >= BIG_CHANGE else (1.0 if magnitude >= MEDIUM_CHANGE else 1.06)
	var volume := 1.05 if magnitude >= BIG_CHANGE else (0.98 if magnitude >= MEDIUM_CHANGE else 0.88)
	Sounds.play(&"money_in" if gained else &"money_out", pitch, volume)
	if magnitude >= MEDIUM_CHANGE and _talk_left <= 0.0:
		_portrait.feel(&"cheer" if gained else &"sweat", 1.8)
	if not Preferences.calm:
		_spawn_particles(gained, magnitude)


func _spawn_particles(gained: bool, magnitude: int) -> void:
	var count := 11 if magnitude >= BIG_CHANGE else (8 if magnitude >= MEDIUM_CHANGE else 6)
	var card := _card()
	var origin := Vector2(card.end.x + 8.0, MONEY_TOP + 10.0) if gained else Vector2(card.end.x - 4.0, MONEY_TOP + 42.0)
	for index: int in count:
		var spread := (float(index) / maxf(1.0, float(count - 1)) - 0.5) * 1.15
		var angle := (-0.85 + spread) if gained else (1.15 + spread * 0.85)
		var speed := randf_range(125.0, 245.0) if gained else randf_range(80.0, 175.0)
		var max_life := randf_range(0.55, 0.95)
		var kind := 0
		var tint := Palette.STRIKE
		if gained:
			kind = 0 if index % 2 == 0 else 1
			tint = Kit.GOLD_LIGHT if index % 3 == 0 else (Palette.SIGNED if index % 3 == 1 else Kit.CREAM)
		else:
			kind = 2
			tint = Palette.STRIKE if index % 2 == 0 else Kit.CREAM
		_particles.append({
			"pos": origin + Vector2(randf_range(-16.0, 10.0), randf_range(-10.0, 12.0)),
			"vel": Vector2.from_angle(angle) * speed,
			"rot": randf_range(-0.6, 0.6),
			"spin": randf_range(-7.0, 7.0),
			"size": randf_range(6.5, 11.0),
			"life": max_life,
			"max_life": max_life,
			"color": tint,
			"kind": kind,
		})


func _process(delta: float) -> void:
	super(delta)
	var active := _left > 0.0 or _pulse > 0.0 or not _particles.is_empty() or not is_equal_approx(_shown, _cash)
	if not active:
		return
	_age += delta
	_left = maxf(0.0, _left - delta)
	_pulse = maxf(0.0, _pulse - delta / 1.5)
	_shown = _cash if Preferences.calm or absf(_shown - _cash) < 100.0 else lerpf(_shown, _cash, 1.0 - exp(-9.0 * delta))
	_update_amount_look()
	_step_particles(delta)
	_write()
	_front.queue_redraw()


func _step_particles(delta: float) -> void:
	var index := _particles.size() - 1
	while index >= 0:
		var part: Dictionary = _particles[index]
		var life: float = float(part["life"]) - delta
		if life <= 0.0:
			_particles.remove_at(index)
		else:
			var vel: Vector2 = part["vel"]
			vel.y += 280.0 * delta
			part["vel"] = vel
			var pos: Vector2 = part["pos"]
			part["pos"] = pos + vel * delta
			part["rot"] = float(part["rot"]) + float(part["spin"]) * delta
			part["life"] = life
		index -= 1


func _update_amount_look() -> void:
	var gained := _change > 0
	var upper := GildedText.DEFAULT_UPPER.lerp(GAIN_TEXT_UPPER if gained else LOSS_TEXT_UPPER, _pulse)
	var lower := GildedText.DEFAULT_LOWER.lerp(GAIN_TEXT_LOWER if gained else LOSS_TEXT_LOWER, _pulse)
	_amount.set_tint(upper, lower)
	_amount.pivot_offset = _amount.size * 0.5
	if Preferences.calm or _age >= 0.55 or _change == 0:
		_amount.scale = Vector2.ONE
		_amount.position = Vector2(9.0, MONEY_TOP + 2.0)
		return
	if gained:
		var bump := clampf(1.0 + 0.18 * exp(-6.5 * _age) * cos(16.0 * _age), 0.96, 1.18)
		_amount.scale = Vector2.ONE * bump
		_amount.position = Vector2(9.0, MONEY_TOP + 2.0)
	else:
		var rattle := sin(_age * 52.0) * exp(-7.5 * _age) * (7.5 if _big else 5.0)
		var dip := 1.0 - 0.06 * exp(-9.0 * _age)
		_amount.scale = Vector2(1.0 / dip, dip)
		_amount.position = Vector2(9.0 + rattle, MONEY_TOP + 2.0)


func _reset_amount_look() -> void:
	_amount.set_tint(GildedText.DEFAULT_UPPER, GildedText.DEFAULT_LOWER)
	_amount.scale = Vector2.ONE
	_amount.position = Vector2(9.0, MONEY_TOP + 2.0)


func _write() -> void:
	_amount.text = GameClient.format_money(int(_shown))
	queue_redraw()


func _make_room() -> void:
	_amount.position = Vector2(9.0, MONEY_TOP + 2.0)
	_amount.size = Vector2(size.x - SPARE - STRIPE - 14.0, 36)
	_amount.pivot_offset = _amount.size * 0.5
	debt_tab.position = Vector2(10.0, WHOLE - 1.0)
	debt_tab.size = Vector2(size.x - SPARE - 20.0, DebtTab.TALL)


## My card does not move: the money has to be where I look for it.
func _shape() -> void:
	custom_minimum_size.y = WHOLE
	_portrait.position = Vector2(PAD + 1.0, PAD + 1.0)
	_portrait.size = Vector2.ONE * FACE_IN_TURN
	queue_redraw()
	_front.queue_redraw()


func _card() -> Rect2:
	return Rect2(0, 0, size.x - SPARE, WHOLE)


func _draw() -> void:
	if _pulse > 0.01 and _change != 0:
		var card := _card()
		var aura := Palette.SIGNED if _change > 0 else Palette.STRIKE
		var boost := 1.15 if _big else 0.85
		for ring: int in 4:
			var expand := 2.0 + float(ring) * 3.0 + (1.0 - _pulse) * (6.0 if not Preferences.calm else 0.0)
			var alpha := clampf((0.46 - float(ring) * 0.095) * _pulse * boost, 0.0, 0.65)
			draw_rect(card.grow(expand), Color(aura, alpha))
	super()


func _draw_ground(card: Rect2) -> void:
	Kit.plate(self, Kit.box(card), Kit.CREAM, 3.0, Vector2(4, 5))
	var head := Rect2(card.position, Vector2(card.size.x, MONEY_TOP))
	if _in_turn or is_hovered():
		draw_colored_polygon(Kit.inside(Kit.box(head), 1.5), _ground())
	if _in_turn:
		Kit.halftone(self, Kit.inside(Kit.box(head), 2.0), Palette.STRIKE, PackedFloat32Array([0.0, 0.1, 0.34, 0.12]), 7.0)
	var strip := Rect2(1.5, MONEY_TOP, card.size.x - STRIPE - 1.5, WHOLE - MONEY_TOP - 1.5)
	if (_pulse > 0.01 or _left > 0.0) and _change != 0:
		var gained := _change > 0
		var blend := clampf(0.55 * _pulse + 0.16 * minf(1.0, _left), 0.0, 0.72)
		var fill := Kit.CREAM.lerp(GAIN_MINT if gained else LOSS_CORAL, blend)
		draw_rect(strip, fill)
		if _pulse > 0.01:
			var dots_color := GAIN_DEEP if gained else Palette.STRIKE
			var dot_a := 0.28 * _pulse
			Kit.halftone(self, Kit.inside(Kit.box(strip), 1.0), dots_color, PackedFloat32Array([dot_a * 0.4, dot_a, dot_a * 0.9, dot_a * 0.25]), 7.0)
		if _left > 0.0:
			var bar_color := GAIN_DEEP if gained else Palette.STRIKE
			draw_rect(Rect2(1.5, MONEY_TOP + 1.5, card.size.x - STRIPE - 1.5, 4.0), Color(bar_color, minf(1.0, _left * 2.0)))
	draw_rect(Rect2(0, MONEY_TOP - 1.0, card.size.x - STRIPE, 2.5), Palette.INK)
	var foot := Rect2(9.0, WHOLE - 8.0, card.size.x - STRIPE - 18.0, 0)
	var worth := "PATRIMÔNIO: %s" % GameClient.format_money(_worth)
	draw_string(Kit.UPRIGHT, foot.position, worth, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fit(Kit.UPRIGHT, worth, 15, foot.size.x), Palette.INK)


func _draw_waiting(words: Rect2) -> void:
	draw_string(Kit.UPRIGHT, words.position + Vector2(0, 36), _name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, words.size.x, 25, Palette.INK)
	_draw_note(words.position + Vector2(0, 60), words)


func _draw_turn(words: Rect2) -> void:
	_draw_slab("Sua vez", Rect2(words.position + Vector2(-3, 7), Vector2(words.size.x + 3.0, 30)))
	_draw_task(words.position + Vector2(0, 54), words.size.x)
	_draw_note(words.position + Vector2(0, 73), words)


func _draw_front() -> void:
	super()
	# Draw particles behind the callout plaque so nothing ever obscures the amount delta.
	_draw_particles()
	if _left > 0.0 and _change != 0:
		_draw_delta_badge()


func _draw_delta_badge() -> void:
	var card := _card()
	var gained := _change > 0
	var fade := minf(1.0, _left / 0.55)
	var pop := 1.0
	if not Preferences.calm:
		if _age < 0.11:
			pop = lerpf(0.4, 1.15, _age / 0.11)
		elif _age < 0.18:
			pop = lerpf(1.15, 1.0, (_age - 0.11) / 0.07)
	var float_y := 0.0
	if not Preferences.calm:
		float_y = (-10.0 * minf(1.0, _age / 2.2)) if gained else (5.0 * minf(1.0, _age / 1.5))
	var label := ("%s%s" % ["+" if gained else "−", GameClient.short_money(absi(_change))]).to_upper()
	var font_size := 26 if _big else 24
	var text_w := Kit.wide(Kit.UPRIGHT, label, font_size)
	var badge_w := text_w + 54.0
	var badge_h := 44.0 if _big else 40.0
	var anchor := Vector2(card.end.x - 4.0, MONEY_TOP + 10.0 + float_y)
	var pivot := anchor + Vector2(badge_w * 0.5, badge_h * 0.5)
	var tilt := 0.0 if Preferences.calm else (-0.035 if gained else 0.035)
	_front.draw_set_transform(pivot, tilt, Vector2.ONE * pop)
	var local_rect := Rect2(-badge_w * 0.5, -badge_h * 0.5, badge_w, badge_h)
	var shape := Kit.slab(local_rect, 7.0)
	var bg := GAIN_DEEP if gained else Palette.STRIKE
	Kit.plate(_front, shape, Color(bg, fade), 3.0, Vector2(4, 5))
	var dot_tint := Palette.SIGNED if gained else Palette.DEBT
	Kit.halftone(_front, Kit.inside(shape, 2.5), dot_tint, PackedFloat32Array([0.05 * fade, 0.25 * fade, 0.35 * fade, 0.1 * fade]), 6.5)
	# Crisp vector arrow so we never depend on triangle glyphs in custom fonts.
	var arrow_center := Vector2(local_rect.position.x + 22.0, 0.0)
	var arrow := PackedVector2Array([
		arrow_center + Vector2(0.0, -8.0),
		arrow_center + Vector2(8.0, 7.0),
		arrow_center + Vector2(-8.0, 7.0),
	]) if gained else PackedVector2Array([
		arrow_center + Vector2(0.0, 8.0),
		arrow_center + Vector2(8.0, -7.0),
		arrow_center + Vector2(-8.0, -7.0),
	])
	_front.draw_colored_polygon(arrow, Color(Kit.GOLD_LIGHT if gained else Kit.CREAM, fade))
	Kit.edge(_front, arrow, Color(Palette.INK, fade), 2.5)
	var text_pos := Vector2(local_rect.position.x + 38.0, float(font_size) * 0.36)
	_front.draw_string_outline(Kit.UPRIGHT, text_pos + Vector2(1.0, 1.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(Palette.INK, fade))
	_front.draw_string(Kit.UPRIGHT, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(Kit.CREAM, fade))
	if not Preferences.calm and _age < 0.9:
		var spark_scale := 1.0 - _age / 0.9
		Kit.sparks(_front, Vector2(local_rect.end.x + 2.0, -badge_h * 0.22), -0.35, 22.0 * (0.7 + 0.5 * spark_scale))
		if _big:
			Kit.sparks(_front, Vector2(local_rect.end.x - 10.0, local_rect.end.y + 4.0), 0.72, 16.0 * (0.7 + 0.5 * spark_scale))
	_front.draw_set_transform(Vector2.ZERO)


func _draw_particles() -> void:
	for part: Dictionary in _particles:
		var pos: Vector2 = part["pos"]
		var rot: float = part["rot"]
		var half: float = part["size"]
		var life_share := clampf(float(part["life"]) / float(part["max_life"]), 0.0, 1.0)
		var color: Color = part["color"]
		var draw_color := Color(color, life_share)
		var ink_color := Color(Palette.INK, life_share)
		var kind: int = part["kind"]
		var shape: PackedVector2Array
		match kind:
			0:
				# Stylized mini bill rectangle.
				shape = PackedVector2Array([
					Vector2(-half * 0.9, -half * 0.5),
					Vector2(half * 0.9, -half * 0.5),
					Vector2(half * 0.9, half * 0.5),
					Vector2(-half * 0.9, half * 0.5),
				])
			1:
				# Four-point comic spark star.
				shape = PackedVector2Array([
					Vector2(0.0, -half * 1.15),
					Vector2(half * 0.32, -half * 0.32),
					Vector2(half * 1.15, 0.0),
					Vector2(half * 0.32, half * 0.32),
					Vector2(0.0, half * 1.15),
					Vector2(-half * 0.32, half * 0.32),
					Vector2(-half * 1.15, 0.0),
					Vector2(-half * 0.32, -half * 0.32),
				])
			_:
				# Sharp comic wedge dropping downward on loss.
				shape = PackedVector2Array([
					Vector2(0.0, -half * 0.95),
					Vector2(half * 0.72, half * 0.7),
					Vector2(-half * 0.72, half * 0.7),
				])
		_front.draw_set_transform(pos, rot, Vector2.ONE * (0.45 + 0.55 * life_share))
		_front.draw_colored_polygon(shape, draw_color)
		Kit.edge(_front, shape, ink_color, 1.8)
	_front.draw_set_transform(Vector2.ZERO)
