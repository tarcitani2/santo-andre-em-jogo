class_name Opening
extends Control
## The first seconds of the game: the crest fills up while the pictures and sounds are loaded.
## Loading is quick, so most of the time is only for show, and any key or click ends the show.

signal done

const SHOW_SECONDS := 3.0
const LINE_SECONDS := 0.75
const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")
const TEXT: Font = preload("res://fonts/sinalizacao_negrito.tres")
const LINES: Array[String] = [
	"Varrendo o calçadão da Oliveira Lima…", "Acertando o relógio de Paranapiacaba…", "Reconhecendo firma no cartório…", "Fritando os pastéis do Zé…",
	"Procurando a chave do Doidinho…", "Estacionando o carro do Rei do Rolê…", "Servindo o café da Madame…", "Engomando a capa do Barão…", "Batendo o ponto na fábrica…",
]

var _crest: Crest
var _jobs: Array[Callable] = []
var _job_count := 1
var _time := 0.0
var _first_line := randi() % LINES.size()
var _is_over := false


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP


func start(crest: Crest) -> void:
	_crest = crest
	_crest.level = 0.0
	_crest.presence = 0.0
	_crest.lift = 46.0
	for index: int in Places.ALL.size():
		_jobs.append(Places.picture.bind(index))
	for character: int in Cast.count():
		if not Cast.is_open(character):
			continue
		_jobs.append(Cast.body.bind(character, true))
		_jobs.append(Cast.scenery.bind(character))
		_jobs.append(Cast.hero.bind(character))
		for pose: StringName in Cast.REACTIONS + ([&"joy"] as Array[StringName]):
			_jobs.append(Cast.face.bind(character, pose, true))
			_jobs.append(Cast.face.bind(character, pose))
	for role: StringName in MenuSounds.ROLES:
		_jobs.append(MenuSounds.prepare.bind(role))
	_job_count = _jobs.size()


func _process(delta: float) -> void:
	if _is_over:
		return
	# A slow frame loading does not eat the show.
	_time += minf(delta, 0.05)
	var until := Time.get_ticks_msec() + 7
	while not _jobs.is_empty() and Time.get_ticks_msec() < until:
		(_jobs.pop_back() as Callable).call()
	_crest.presence = _land(clampf(_time / 0.4, 0.0, 1.0))
	_crest.level = progress()
	queue_redraw()
	if _time >= SHOW_SECONDS and _jobs.is_empty():
		_finish()


## Never ahead of what is really loaded. It walks in steps, as somebody carrying boxes.
func progress() -> float:
	var shown := clampf((_time - 0.35) / (SHOW_SECONDS - 0.7), 0.0, 1.0)
	var stepped := shown + 0.035 * sin(shown * TAU * 3.0)
	return clampf(minf(stepped, 1.0 - float(_jobs.size()) / _job_count), 0.0, 1.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed():
		_skip()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not _is_over:
		get_viewport().set_input_as_handled()
		_skip()


func _skip() -> void:
	if _jobs.is_empty():
		_finish()


func _finish() -> void:
	if _is_over:
		return
	_is_over = true
	_crest.level = 1.0
	_crest.presence = 1.0
	hide()
	done.emit()


func _land(share: float) -> float:
	var left := 1.0 - share
	return 1.0 - left * left * (1.0 - 1.9 * share)


func _draw() -> void:
	var share := progress()
	var opacity := clampf((_time - 0.25) * 4.0, 0.0, 1.0)
	var wide := 400.0
	var at := Vector2((size.x - wide) / 2.0, size.y * 0.5 + size.y * Crest.TALL * 0.5 + 4.0)
	const TALL := 16.0
	const SLANT := 9.0
	var rail := func(length: float) -> PackedVector2Array:
		return PackedVector2Array([at + Vector2(SLANT, 0), at + Vector2(length + SLANT, 0), at + Vector2(length, TALL), at + Vector2(0, TALL)])
	draw_colored_polygon(rail.call(wide), Color(Palette.PAPER, 0.16 * opacity))
	if share > 0.01:
		draw_colored_polygon(rail.call(wide * share), Color(Palette.CLOCK, opacity))
	var line := LINES[(_first_line + int(_time / LINE_SECONDS)) % LINES.size()]
	draw_string(TEXT, at + Vector2(-100, 48), line, HORIZONTAL_ALIGNMENT_CENTER, wide + 200.0, 18, Color(Palette.PAPER, 0.8 * opacity))
	draw_string(LETTERS, at + Vector2(wide + 22, TALL + 1), "%d%%" % roundi(share * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(Palette.CLOCK, opacity))
