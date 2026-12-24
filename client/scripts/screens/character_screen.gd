class_name CharacterScreen
extends Control
## Where a person becomes a character: nine parts, a colour and a temper. The temper is tried
## right here, with the same scene the match plays.

signal done

const TRIALS: Dictionary[StringName, String] = {
	&"outbid": "Cobriram minha oferta", &"buys": "Comprei uma rua", &"pays_rent": "Paguei aluguel", &"refuses": "Não vendo", &"attacked": "Levei sabotagem",
}
const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")

## Colours that others in the room already use.
var taken: Array[int] = []

var _values: Dictionary[String, Label] = {}
var _swatches: Array[Button] = []
var _temper_note: Label
var _trial := 0

@onready var model: Model = %Model
@onready var impact: Impact = %Impact
@onready var paper: Paper = %Sheet
@onready var _trials: HFlowContainer = %Trials


func _ready() -> void:
	paper.tab_text = "Ficha do personagem"
	paper.tallest = 620.0
	_build()
	for occasion: StringName in TRIALS:
		var key := Button.new()
		key.text = TRIALS[occasion]
		key.theme_type_variation = &"QuietButton"
		key.pressed.connect(try_out.bind(occasion))
		_trials.add_child(key)
	hide()


func open(others: Array[int]) -> void:
	taken = others
	_refresh()
	show()


func _process(_delta: float) -> void:
	model.visible = not impact.is_busy()


## Plays one scene exactly as the match would.
func try_out(occasion: StringName) -> void:
	_trial += 1
	impact.clear()
	var cue := Impact.Cue.new()
	cue.scene = Acting.scene(occasion, {"look": Preferences.look, "color": Palette.person(Preferences.color)}, Preferences.language, _trial)
	cue.title = "%s, %s" % [TRIALS[occasion], Preferences.look.label("temper").to_lower()]
	impact.play(cue)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()


func _build() -> void:
	for part: String in Appearance.PARTS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var title := Label.new()
		title.text = Appearance.TITLES[part]
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(title)
		line.add_child(_arrow("left", part, -1))
		var value := Label.new()
		value.theme_type_variation = &"Strong"
		value.custom_minimum_size.x = 172.0
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_child(value)
		line.add_child(_arrow("right", part, 1))
		_values[part] = value
		paper.put(line)
	_temper_note = paper.write("", &"Small")
	_temper_note.custom_minimum_size.y = 40.0
	paper.dash()
	var colors := HBoxContainer.new()
	colors.add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "Cor"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	colors.add_child(title)
	for index: int in Palette.PEOPLE.size():
		var swatch := Swatch.new()
		swatch.color = Palette.PEOPLE[index]
		swatch.tooltip_text = Palette.PEOPLE_NAMES[index]
		swatch.pressed.connect(func() -> void:
			Preferences.color = index
			_refresh())
		_swatches.append(swatch)
		colors.add_child(swatch)
	paper.put(colors)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 14)
	for item: Array in [["Sortear", _shuffle, &"LineButton"], ["Pronto", _finish, &"ActionButton"]]:
		var key := Button.new()
		key.text = item[0]
		key.theme_type_variation = item[2]
		key.size_flags_horizontal = SIZE_EXPAND_FILL
		key.pressed.connect(item[1] as Callable)
		keys.add_child(key)
	paper.put(keys)


func _arrow(icon: String, part: String, by: int) -> IconKey:
	return IconKey.create(icon, "%s: %s" % [Appearance.TITLES[part], "anterior" if by < 0 else "próximo"], func() -> void:
		Preferences.look.step(part, by)
		_refresh()
		if part == "temper":
			try_out(TRIALS.keys()[_trial % TRIALS.size()]))


func _shuffle() -> void:
	Preferences.look = Appearance.shuffled()
	_refresh()


func _finish() -> void:
	Preferences.save()
	impact.clear()
	hide()
	done.emit()


func _refresh() -> void:
	for part: String in _values:
		_values[part].text = Preferences.look.label(part)
	_temper_note.text = Appearance.TEMPER_NOTES[Preferences.look.temper()]
	for index: int in _swatches.size():
		_swatches[index].button_pressed = index == Preferences.color
		_swatches[index].disabled = index in taken and index != Preferences.color
		_swatches[index].queue_redraw()
	model.look = Preferences.look
	model.color = Palette.person(Preferences.color)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.INK)


class Swatch:
	extends Button

	var color := Palette.NEUTRAL

	func _init() -> void:
		toggle_mode = true
		theme_type_variation = &"BareButton"
		custom_minimum_size = Vector2(38, 34)

	func _draw() -> void:
		var lean := 7.0
		var shape := PackedVector2Array([Vector2(lean, 2), Vector2(size.x, 2), Vector2(size.x - lean, size.y - 2), Vector2(0, size.y - 2)])
		draw_colored_polygon(shape, Color(color, 0.25) if disabled else color)
		draw_polyline(shape + PackedVector2Array([shape[0]]), Palette.INK, 4.0 if button_pressed else 2.0, true)
		if button_pressed:
			Icons.draw(self, "check", Rect2(size / 2.0 - Vector2(9, 9), Vector2(18, 18)), Palette.INK, 5.0)
