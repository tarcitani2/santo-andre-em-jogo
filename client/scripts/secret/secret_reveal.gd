class_name SecretReveal
extends Control
## The show that opens the secret cast. It follows one song beat by beat: the menu breaks and is
## swallowed, a key turns in the dark, the nine come one after the other and they all dance.
##
## The parts only draw what belongs to a moment. This one keeps the time, the song and the way
## out. `seek` goes anywhere, which is also how the developer mode takes its pictures.

## True to go and see the new ones, false to go back to the menu.
signal done(wants_cast: bool)

const SONG := "res://sounds/music/sz.ogg"
## Bars of the part that goes round, and beats per minute, as in tools/music/baile.py.
const SHAPE := Vector2(8, 130)
## Before this nobody leaves by accident: the fingers are still on the keyboard.
const SKIP_FROM := 5.0
## Farther than this from the song, in seconds, the picture jumps to where it is.
const TOLERANCE := 0.07
const FADE_SECONDS := 0.5
## In the first pictures every part is drawn under the glass, so that the card of video prepares
## its effects while nothing moves yet.
const WARM_UP := 3

## The screen as it was, to be broken.
var picture: Texture2D
var beat := 0.0
## Stands still, for whoever is taking pictures.
var is_frozen := false

var _acts: Array[SecretAct] = []
var _party := SecretParty.new()
var _keys := HBoxContainer.new()
var _hint := Label.new()
var _voice: AudioStreamPlayer
var _jobs: Array[Callable] = []
var _is_over := false
var _pictures := 0


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_ALL


func _ready() -> void:
	var ground := ColorRect.new()
	ground.color = Color.BLACK
	ground.set_anchors_preset(PRESET_FULL_RECT)
	ground.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(ground)
	var shatter := SecretShatter.new()
	shatter.picture = picture
	_acts = [_party, SecretParade.new(), shatter, SecretLock.new()]
	for act: SecretAct in _acts:
		add_child(act)
	_build_keys()
	_prepare()
	grab_focus()
	if Preferences.calm:
		beat = SecretParty.KEYS_AT + 1.0
	_sing()
	_show_beat()


func _build_keys() -> void:
	_keys.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_keys.grow_horizontal = GROW_DIRECTION_BOTH
	_keys.grow_vertical = GROW_DIRECTION_BEGIN
	_keys.offset_bottom = -20.0
	_keys.alignment = BoxContainer.ALIGNMENT_CENTER
	_keys.add_theme_constant_override(&"separation", 18)
	var see := SolidKey.create("Ver os nove", "people", _leave.bind(true))
	see.hug(32, 66.0, 420.0)
	see.has_sparks = true
	var back := SolidKey.create("Voltar ao menu", "back", _leave.bind(false), SolidKey.Tone.PAPER)
	back.hug(25, 56.0, 340.0)
	back.size_flags_vertical = SIZE_SHRINK_CENTER
	MenuSounds.mark(back, &"back")
	_keys.add_child(see)
	_keys.add_child(back)
	_keys.hide()
	add_child(_keys)
	_hint.text = "Esc pula"
	_hint.theme_type_variation = &"PaperSmall"
	_hint.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = GROW_DIRECTION_BEGIN
	_hint.grow_vertical = GROW_DIRECTION_BEGIN
	_hint.offset_right = -18.0
	_hint.offset_bottom = -12.0
	_hint.add_theme_constant_override(&"outline_size", 7)
	_hint.add_theme_color_override(&"font_outline_color", Palette.INK)
	_hint.mouse_filter = MOUSE_FILTER_IGNORE
	_hint.hide()
	add_child(_hint)


## What comes later is loaded while the glass falls, a little on each frame.
func _prepare() -> void:
	for character: int in range(Cast.open_count(), Cast.count()):
		_jobs.append(Cast.body.bind(character, true))
		for pose: StringName in [&"rage", &"shock"]:
			_jobs.append(Cast.face.bind(character, pose, true))
		_jobs.append(Cast.key_picture.bind(character))
		_jobs.append(Cast.face.bind(character, Cast.CALM, true))
		for later: Callable in [Cast.hero.bind(character), Cast.scenery.bind(character)]:
			_jobs.push_front(later)


func _sing() -> void:
	if not ResourceLoader.exists(SONG) or AudioServer.get_driver_name() == "Dummy":
		return
	_voice = AudioStreamPlayer.new()
	_voice.stream = Music.turning(load(SONG) as AudioStreamOggVorbis, SHAPE)
	_voice.bus = Preferences.MUSIC_BUS
	add_child(_voice)
	_voice.play(beat * SecretAct.BEAT)


## Goes to a moment of the song, in beats, and takes the song along.
func seek(to: float) -> void:
	beat = to
	if _voice != null and not is_frozen:
		_voice.seek(to * SecretAct.BEAT)
	_show_beat()


func _process(delta: float) -> void:
	var until := Time.get_ticks_msec() + 5
	while not _jobs.is_empty() and Time.get_ticks_msec() < until:
		(_jobs.pop_back() as Callable).call()
	if is_frozen or _is_over:
		return
	beat += minf(delta, 0.1) / SecretAct.BEAT
	# After the song goes round, its own clock starts over and there is nothing left to match.
	if _voice != null and _voice.playing and beat < SecretParty.KEYS_AT:
		var heard := _voice.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		if absf(heard - beat * SecretAct.BEAT) > TOLERANCE and heard > 0.0:
			beat = heard / SecretAct.BEAT
	_show_beat()


func _show_beat() -> void:
	var spans: Array[Vector2] = [Vector2(SecretParty.FROM, INF), Vector2(SecretParade.FROM, SecretParty.FROM),
		Vector2(-INF, SecretLock.FALL), Vector2(SecretShatter.GONE, SecretLock.OPEN)]
	for index: int in _acts.size():
		var act := _acts[index]
		act.visible = (beat >= spans[index].x and beat < spans[index].y) or _pictures < WARM_UP
		if act.visible:
			act.play(beat)
	_pictures += 1
	_hint.visible = beat >= SKIP_FROM and beat < SecretParty.FROM
	if beat >= SecretParty.KEYS_AT and not _keys.visible:
		_keys.show()
		(_keys.get_child(0) as Control).grab_focus()
	elif beat < SecretParty.KEYS_AT:
		_keys.hide()


func _input(event: InputEvent) -> void:
	if _is_over or not event.is_pressed() or event.is_echo():
		return
	var is_escape := event.is_action_pressed(&"ui_cancel")
	if beat >= SecretParty.FROM:
		if is_escape:
			get_viewport().set_input_as_handled()
			_leave(false)
		return
	if event is InputEventKey or event is InputEventMouseButton:
		# Nothing under the show hears a key.
		get_viewport().set_input_as_handled()
		if beat >= SKIP_FROM and (is_escape or event.is_action_pressed(&"ui_accept") or event is InputEventMouseButton):
			seek(SecretParty.FROM)


func _leave(wants_cast: bool) -> void:
	if _is_over:
		return
	_is_over = true
	if _voice != null:
		create_tween().tween_property(_voice, ^"volume_linear", 0.0, FADE_SECONDS)
	done.emit(wants_cast)
