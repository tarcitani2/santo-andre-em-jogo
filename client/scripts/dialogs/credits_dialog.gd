class_name CreditsDialog
extends Overlay
## Who made the game and with what. To add somebody, write a line in CREDITS: label, text and
## drawing.

const SIDE := Vector2(1000, 598)
const TEAR: Array[Vector2] = [Vector2(0.47, 0.0), Vector2(0.44, 0.13), Vector2(0.462, 0.17), Vector2(0.435, 0.4), Vector2(0.452, 0.45), Vector2(0.44, 1.0)]
## Who made it opens the developer mode, for whoever insists: these lines of CREDITS, this many
## clicks, each one soon after the other.
const MAKERS: Array[int] = [0, 2]
const CLICKS := 5
const PATIENCE_MS := 1500
const CREDITS: Array[Array] = [
	["Criação e direção", "Colaboradores do projeto Santo André em jogo", "chair"],
	["Artes dos personagens e da cidade", "Direção do projeto", "palette"],
	["Programação, sons e trilha", "Agentes de IA, com direção humana", "code"],
	["Feito com", "Godot Engine (MIT), Rust e godot-rust (MPL 2.0)", "gamepad"],
	["Licença", "Código aberto, MIT.\nAs demais estão em LICENCAS-DE-TERCEIROS.txt", "doc"],
]

var _frame: Frame
var _found := Callable()
var _clicks := 0
var _clicked_at := 0


static func open(on: Node, found := Callable()) -> void:
	var dialog := CreditsDialog.new()
	dialog._found = found
	on.add_child(dialog)


func _init() -> void:
	super()
	add_child(Blur.create(0.62))
	_frame = Frame.create(Frame.Look.WIDE, "Créditos", &"clapper", SIDE)
	_frame.has_towers = false
	_frame.close_pressed.connect(close)
	add_child(_frame)
	var card := Postcard.create(_frame, 1, TEAR)
	card.focus_x = 0.56
	card.at_x = 0.225
	var logo := Logo.new()
	logo.has_plate = true
	logo.position = Vector2(58, 74)
	logo.size = Vector2(330, 212)
	card.add_child(logo)
	var version := LabelPlate.create("Versão %s" % GameClient.core_version(), Vector2(176, 34))
	version.position = Vector2(SIDE.x * 0.16, 292)
	card.add_child(version)
	_frame.body.offset_left = SIDE.x * 0.47
	_frame.body.add_theme_constant_override(&"separation", 2)
	for index: int in CREDITS.size():
		var row := InfoRow.create(CREDITS[index][0], CREDITS[index][1], CREDITS[index][2])
		if index in MAKERS:
			row.mouse_filter = MOUSE_FILTER_STOP
			row.gui_input.connect(_count)
		_frame.body.add_child(row)
	var names: Array[String] = []
	for character: int in Cast.open_count():
		names.append(Cast.title(character))
	_frame.body.add_child(InfoRow.create("Elenco", ", ".join(names), "people"))
	var back := SolidKey.create("Voltar ao menu", "back", close)
	MenuSounds.mark(back, &"back")
	back.size = Vector2(350, 70)
	back.custom_minimum_size = back.size
	back.position = Vector2((SIDE.x - back.size.x) / 2.0, SIDE.y - 54.0)
	_frame.add_child(back)


func _ready() -> void:
	super()
	resized.connect(_place)
	_place()
	land(_frame)


func _count(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT or not _found.is_valid():
		return
	var now := Time.get_ticks_msec()
	_clicks = _clicks + 1 if now - _clicked_at <= PATIENCE_MS else 1
	_clicked_at = now
	if _clicks < CLICKS:
		MenuSounds.play(&"select")
		return
	MenuSounds.play(&"all_ready")
	var found := _found
	_found = Callable()
	close()
	found.call()


func _place() -> void:
	_frame.position = (size - SIDE) / 2.0 + Vector2(0, 16)
