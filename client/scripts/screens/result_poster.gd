class_name ResultPoster
extends Control
## The end: the winner as large as the screen and the receipt of the match, where everybody
## finally sees how much the others were worth.

signal done

const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")
const FEELINGS: Array[Acting.Feeling] = [Acting.Feeling.JOY, Acting.Feeling.SMUG]

var _model := Model.new()
var _paper := Paper.new()
## Drawn over the winner.
var _letters := Control.new()
var _name := ""
var _words := ""
var _color := Palette.CLOCK
var _time := 0.0
var _act := 0


func _ready() -> void:
	_model.has_burst = false
	add_child(_model)
	add_child(_letters)
	_letters.mouse_filter = MOUSE_FILTER_IGNORE
	_letters.set_anchors_preset(PRESET_FULL_RECT)
	_letters.draw.connect(_draw_letters)
	add_child(_paper)
	_model.acted.connect(func() -> void:
		_act += 1
		_model.act(FEELINGS[_act % FEELINGS.size()]))
	resized.connect(_lay_out)
	hide()


func show_result(data: MatchData, event: Dictionary) -> void:
	var winner: int = event["winner"]
	_name = data.player_name(winner)
	_color = data.player_color(winner)
	_words = " ".join(Lines.pick(&"wins", data.look(winner).temper(), Preferences.language, event.hash()))
	_model.look = data.look(winner)
	_model.color = _color
	_paper.clear()
	_paper.tab_text = "Recibo da partida"
	_paper.tab_note = "Rodada %d" % int(data.view.get("round", 1))
	_paper.tab_color = Palette.SIGNED
	_paper.write(GoalsText.REASONS.get(event["reason"], ""), &"Heading")
	var place := 0
	for standing: Dictionary in event["standings"]:
		place += 1
		_paper.dash()
		var id: int = standing["player"]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		line.add_child(Portrait.create(data.person(id), Vector2(44, 50)))
		var who := _cell("%dº %s" % [place, data.player_name(id)], &"Heading")
		who.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(who)
		line.add_child(_cell("faliu" if standing["bankrupt"] else GoalsText.titles(standing["streets"]), &"Small"))
		var total := _cell(GameClient.format_money(standing["net_worth"]), &"Strong")
		total.custom_minimum_size.x = 142.0
		total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(total)
		_paper.put(line)
	_paper.dash()
	_paper.button("Voltar para a sala", done.emit, &"ActionButton")
	_time = 0.0
	_act = 0
	_lay_out()
	show()
	_model.act(Acting.Feeling.JOY)


func _cell(text: String, style: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = style
	return label


func _lay_out() -> void:
	var tall := minf(size.y - 96.0, 560.0)
	_paper.position = Vector2(size.x * 0.56, (size.y - tall) / 2.0)
	_paper.size = Vector2(size.x * 0.4, tall)
	_model.position = Vector2(size.x * 0.02, 0)
	_model.size = Vector2(size.x * 0.52, size.y * 0.94)


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()
		_letters.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.INK)
	var turn := 0.0 if Preferences.calm else _time * 0.05
	var middle := Vector2(size.x * 0.28, size.y * 0.58)
	for ray: int in 22:
		var angle := TAU * ray / 22.0 + turn
		draw_colored_polygon(PackedVector2Array([middle, middle + Vector2.from_angle(angle) * size.x, middle + Vector2.from_angle(angle + 0.15) * size.x]), _color)


func _draw_letters() -> void:
	var enter := 1.0 if Preferences.calm else 1.0 - pow(1.0 - clampf(_time / 0.35, 0.0, 1.0), 3.0)
	_letters.draw_set_transform(Vector2(size.x * 0.035 - (1.0 - enter) * size.x * 0.6, size.y * 0.8), -0.08)
	_shout(_name, 0.0, size.y * 0.2, Palette.PAPER)
	_shout(_words, size.y * 0.145, size.y * 0.13, Palette.CLOCK)


func _shout(text: String, top: float, height: float, color: Color) -> void:
	var letters := int(height)
	while letters > 20 and LETTERS.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > size.x * 0.52:
		letters -= 2
	_letters.draw_string_outline(LETTERS, Vector2(5, top + 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, int(letters * 0.24), Palette.INK)
	_letters.draw_string_outline(LETTERS, Vector2(0, top), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, int(letters * 0.24), Palette.INK)
	_letters.draw_string(LETTERS, Vector2(0, top), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, color)
