class_name ResultPoster
extends Control
## The end: the winner as large as the screen and the final standings, where everybody finally
## sees how much the others were worth.

signal done

const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")
## Of the frame with the standings: share of the screen, narrowest and widest.
const SHARE := 0.45
const NARROW := 510.0
const WIDE := 660.0
const EDGE := 26.0
## The title rises over the frame.
const RISE := 68.0
const TALLEST := 650.0
## The band with the name crosses the screen going uphill, from this share of the height. The
## winner stands behind it, so no word ever covers a face.
const BAND := 0.75
const LEAN := -0.08
const ROW_EVERY := 0.07

var _model := Model.new()
var _frame: Frame
## Drawn over the winner.
var _letters := Control.new()
var _name := ""
var _words := ""
var _color := Palette.CLOCK
var _time := 0.0


func _ready() -> void:
	_model.has_burst = false
	_model.fill = 0.96
	texture_repeat = TEXTURE_REPEAT_ENABLED
	add_child(_model)
	add_child(_letters)
	_letters.mouse_filter = MOUSE_FILTER_IGNORE
	_letters.set_anchors_preset(PRESET_FULL_RECT)
	_letters.draw.connect(_draw_letters)
	# Always the same picture: in the others the face would be under the name.
	_model.acted.connect(_model.act.bind(Acting.Feeling.JOY))
	resized.connect(_lay_out)
	hide()


func show_result(data: MatchData, event: Dictionary) -> void:
	var winner: int = event["winner"]
	_name = data.player_name(winner)
	_color = data.player_color(winner)
	_words = " ".join(Lines.pick(&"wins", Cast.temper(data.character(winner)), Preferences.language, event.hash()))
	_model.character = data.character(winner)
	_build_frame(data, event)
	_time = 0.0
	_lay_out()
	show()
	_model.act(Acting.Feeling.JOY)


func _build_frame(data: MatchData, event: Dictionary) -> void:
	if _frame != null:
		_frame.queue_free()
	_frame = Frame.create(Frame.Look.WIDE, "Fim de jogo", &"crown", Vector2(NARROW, TALLEST))
	_frame.has_towers = false
	_frame.custom_minimum_size = Vector2.ZERO
	_frame.banner.scale = Vector2.ONE * Modal.TITLE_SCALE
	_frame.body.offset_top = Modal.TOP
	_frame.close_pressed.connect(done.emit)
	add_child(_frame)
	var body := _frame.body
	var reason := CardBox.words(body, GoalsText.REASONS.get(event["reason"], ""), &"Strong")
	reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reason.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reason.size_flags_vertical = SIZE_EXPAND_FILL
	var standings: Array = event["standings"]
	for index: int in standings.size():
		var row := StandingRow.create(index + 1, standings[index], data)
		body.add_child(row)
		row.enter(0.2 + index * ROW_EVERY)
	var foot := Control.new()
	foot.size_flags_vertical = SIZE_EXPAND_FILL
	foot.size_flags_stretch_ratio = 0.4
	body.add_child(foot)
	var back := SolidKey.create("Voltar para a sala", "back", done.emit)
	back.custom_minimum_size.y = 62.0
	body.add_child(back)


func _lay_out() -> void:
	if _frame == null:
		return
	var wide := clampf(size.x * SHARE, NARROW, WIDE)
	# Fewer people, shorter frame.
	var tall := clampf(_frame.body.get_combined_minimum_size().y + Modal.TOP + 96.0, 0.0, minf(size.y - RISE - EDGE / 2.0, TALLEST))
	_frame.size = Vector2(wide, tall)
	_frame.position = Vector2(size.x - wide - EDGE, maxf(RISE, (size.y - tall) / 2.0 + RISE / 3.0))
	# A little behind the band, because the pictures end in a straight cut.
	_model.size = Vector2(_frame.position.x - EDGE / 2.0, size.y * BAND + 14.0)


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()
		_letters.queue_redraw()


func _draw() -> void:
	var area := Kit.box(Rect2(Vector2.ZERO, size))
	draw_colored_polygon(area, _color)
	Kit.halftone(self, area, Palette.PAPER, PackedFloat32Array([0.0, 0.1, 0.4, 0.25]), 9.0)
	var turn := 0.0 if Preferences.calm else _time * 0.05
	var middle := Vector2(_model.size.x * 0.5, size.y * 0.5)
	for ray: int in 18:
		var angle := TAU * ray / 18.0 + turn
		draw_colored_polygon(PackedVector2Array([middle, middle + Vector2.from_angle(angle) * size.x * 1.2, middle + Vector2.from_angle(angle + 0.17) * size.x * 1.2]), _color.darkened(0.62))


func _draw_letters() -> void:
	var enter := 1.0 if Preferences.calm else 1.0 - pow(1.0 - clampf(_time / 0.35, 0.0, 1.0), 3.0)
	_letters.draw_set_transform(Vector2(-(1.0 - enter) * size.x * 0.7, size.y * BAND), LEAN)
	for layer: Array in [[Palette.INK, 0.0], [Kit.CREAM, 5.0], [Palette.INK, 11.0]]:
		_letters.draw_rect(Rect2(-size.x * 0.1, layer[1], size.x * 1.3, size.y), layer[0])
	_letters.draw_set_transform(Vector2(size.x * 0.03 - (1.0 - enter) * size.x * 0.9, size.y * BAND), LEAN)
	_shout(_name, size.y * 0.125, size.y * 0.12, Palette.PAPER)
	_shout(_words, size.y * 0.215, size.y * 0.08, Palette.CLOCK)


func _shout(text: String, top: float, height: float, color: Color) -> void:
	var letters := int(height)
	while letters > 20 and LETTERS.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > _model.size.x * 0.92:
		letters -= 2
	_letters.draw_string_outline(LETTERS, Vector2(5, top + 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, int(letters * 0.24), Palette.INK)
	_letters.draw_string_outline(LETTERS, Vector2(0, top), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, int(letters * 0.24), Palette.INK)
	_letters.draw_string(LETTERS, Vector2(0, top), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, color)
