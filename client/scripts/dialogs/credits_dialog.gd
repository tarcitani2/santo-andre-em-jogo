class_name CreditsDialog
extends Overlay
## Who made the game, as an unsolved case: a cork board with the clues in the middle, the whole cast as
## suspects around them, red string and, in the end, the stamp. To change a line, change CLUES.

## Everything is placed on a board of this size, in the middle of the screen.
const STAGE := Vector2(1280, 720)
## Label, text, drawing, area and angle. The first one is the centre of the case.
const CLUES: Array[Array] = [
	["Criação e direção", "Colaboradores do projeto Santo André em jogo", "chair", Rect2(470, 268, 340, 108), -0.02],
	["Artes dos personagens e da cidade", "Direção do projeto", "palette", Rect2(262, 132, 300, 88), -0.05],
	["Programação, sons e trilha", "Agentes de IA, com direção humana", "code", Rect2(712, 128, 306, 92), 0.04],
	["Feito com", "Godot Engine (MIT), Rust e godot-rust (MPL 2.0)", "gamepad", Rect2(246, 416, 280, 98), 0.03],
	["Licença", "Código aberto, MIT. As demais: LICENCAS-DE-TERCEIROS.txt", "doc", Rect2(754, 416, 282, 98), -0.03],
]
## Which clues are tied to which.
const THREADS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 4)]
## Middle and angle of the photo of each one of the cast.
const PHOTOS: Array[Vector3] = [
	Vector3(98, 164, -0.08), Vector3(172, 306, 0.07), Vector3(92, 440, 0.05), Vector3(176, 584, -0.06),
	Vector3(326, 612, 0.05), Vector3(470, 604, -0.07), Vector3(640, 618, 0.03), Vector3(806, 606, -0.04), Vector3(954, 612, 0.07),
	Vector3(1106, 584, -0.05), Vector3(1184, 440, 0.06), Vector3(1108, 306, -0.07), Vector3(1184, 170, 0.07),
]
## The suspects with a string of their own, and the clue it goes to.
const SUSPECTS: Dictionary[int, int] = {1: 1, 3: 3, 5: 3, 7: 4, 9: 4, 11: 2}
## Who made it opens the developer mode, for whoever insists: these clues, this many clicks, each
## one soon after the other.
const MAKERS: Array[int] = [0, 2]
const CLICKS := 5
const PATIENCE_MS := 1500
const CREST := Rect2(936, 24, 88, 88)
const PIECE_SECONDS := 0.045
const TIES_AT := 0.95
const TIE_SECONDS := 0.09

var _board := EvidenceBoard.new()
var _stage := Control.new()
var _stamp := CaseStamp.new()
var _bubble := Bubble.new()
var _photos: Array[Polaroid] = []
var _found := Callable()
var _clicks := 0
var _clicked_at := 0


static func open(on: Node, found := Callable()) -> void:
	var dialog := CreditsDialog.new()
	dialog._found = found
	on.add_child(dialog)


## Brings the photos in the background, when somebody is about to open it.
static func prepare() -> void:
	for character: int in Cast.open_count():
		Cast.prepare_face(character, Cast.CALM)


func _init() -> void:
	super()
	add_child(_board)
	_stage.size = STAGE
	_stage.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_stage)
	_board.strings.size = STAGE
	_stage.add_child(_board.strings)
	var clues: Array[ClueCard] = []
	for index: int in CLUES.size():
		var clue := CLUES[index]
		var card := ClueCard.create(clue[0], clue[1], clue[2], clue[3], clue[4], Color("ffe39a") if index == 0 else Kit.CREAM, 20 if index == 0 else 17)
		if index in MAKERS:
			card.mouse_filter = MOUSE_FILTER_STOP
			card.gui_input.connect(_count)
		clues.append(card)
		_stage.add_child(card)
	for character: int in mini(PHOTOS.size(), Cast.open_count()):
		var place := PHOTOS[character]
		var photo := Polaroid.create(character, Vector2(place.x, place.y), place.z)
		photo.spoke.connect(_speak)
		photo.fell_silent.connect(func(_who: Polaroid) -> void: _bubble.hide())
		_photos.append(photo)
		_stage.add_child(photo)
	for thread: Vector2i in THREADS:
		_board.ties.append([clues[thread.x], clues[thread.y]])
	for suspect: int in SUSPECTS:
		if suspect < _photos.size():
			_board.ties.append([_photos[suspect], clues[SUSPECTS[suspect]]])
	_board.pins.size = STAGE
	_board.pins.z_index = 3
	_stage.add_child(_board.pins)
	_stage.add_child(CaseTitle.create("Quem fez isso?", "Caso nº %s" % GameClient.core_version(), Vector2(STAGE.x / 2.0, 62)))
	var crest := Logo.new()
	crest.has_plate = true
	crest.size = CREST.size
	crest.position = CREST.position
	crest.rotation = 0.05
	_stage.add_child(crest)
	_stamp.position = Vector2(640, 462)
	_stage.add_child(_stamp)
	_bubble.size = Vector2(236, 84)
	_bubble.z_index = 4
	_bubble.hide()
	_stage.add_child(_bubble)
	var back := SolidKey.create("Voltar ao menu", "back", close, SolidKey.Tone.PAPER)
	MenuSounds.mark(back, &"back")
	back.size = Vector2(236, 52)
	back.position = Vector2(30, 28)
	add_child(back)


func _ready() -> void:
	super()
	resized.connect(_place)
	_place()
	if Preferences.calm:
		_board.tied = _board.ties.size()
	else:
		_pin_everything()


## One thing after the other, from the middle to the edges, then the strings and the verdict.
func _pin_everything() -> void:
	_stamp.hide()
	for piece: Node in _stage.get_children():
		if piece is ClueCard or piece is Polaroid:
			(piece as Control).modulate.a = 0.0
	while not _photos.all(func(photo: Polaroid) -> bool: return photo.is_ready()):
		await get_tree().process_frame
	for photo: Polaroid in _photos:
		photo.rehearse()
	var tween := create_tween().set_parallel()
	var index := 0
	for piece: Node in _stage.get_children():
		if piece is ClueCard or piece is Polaroid:
			var paper := piece as Control
			var late := index * PIECE_SECONDS
			paper.scale = Vector2.ONE * 1.5
			tween.tween_property(paper, ^"modulate:a", 1.0, 0.06).set_delay(late)
			tween.tween_property(paper, ^"scale", Vector2.ONE, 0.2).set_delay(late).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if index % 3 == 0:
				tween.tween_callback(Sounds.play.bind(&"card")).set_delay(late)
			index += 1
	var all := _board.ties.size()
	tween.tween_property(_board, ^"tied", float(all), all * TIE_SECONDS).set_delay(TIES_AT)
	tween.tween_callback(_stamp.fall).set_delay(TIES_AT + all * TIE_SECONDS + 0.15)


func _speak(who: Polaroid) -> void:
	_bubble.say(Cast.says(who.character))
	# Beside the photo, on the side of the middle of the board.
	_bubble.is_mirrored = who.position.x + _bubble.size.x + who.size.x > STAGE.x - 40.0
	_bubble.position = who.position + Vector2(8.0 - _bubble.size.x if _bubble.is_mirrored else who.size.x - 8.0, -18.0)
	_bubble.show()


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
	_stage.position = (size - STAGE) / 2.0
