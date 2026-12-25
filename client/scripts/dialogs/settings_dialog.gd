class_name SettingsDialog
extends Overlay
## Settings of this computer, in three tabs. Everything applies at once and is saved on closing.
## A new setting is a value in Preferences and a line in `_picture`, `_sound` or `_game`.

const SIDE := Vector2(960, 606)
const TABS: Array[Array] = [["Vídeo", "screen"], ["Som", "sound"], ["Jogo", "gamepad"]]
const TEAR: Array[Vector2] = [Vector2(0.24, 0.0), Vector2(0.2, 0.12), Vector2(0.222, 0.17), Vector2(0.186, 0.36), Vector2(0.206, 0.42), Vector2(0.19, 0.7), Vector2(0.212, 0.78), Vector2(0.2, 1.0)]
const WINDOWS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(3840, 2160)]
const LIMITS: Array[int] = [0, 30, 60, 75, 120, 144, 165, 240, 360]
const SHARPNESS: Array[float] = [0.5, 0.75, 1.0, 1.5]
const SMOOTHING: Array[int] = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]

var _frame: Frame
var _rows := VBoxContainer.new()
var _tabs: Array[SolidKey] = []
var _tab := 0


static func open(on: Node) -> void:
	on.add_child(SettingsDialog.new())


func _init() -> void:
	super()
	add_child(Blur.create(0.62))
	_frame = Frame.create(Frame.Look.WIDE, "Ajustes", &"gear", SIDE)
	_frame.has_teeth = true
	_frame.has_towers = false
	_frame.close_pressed.connect(close)
	add_child(_frame)
	var card := Postcard.create(_frame, 0, TEAR)
	# The clock tower of Paranapiacaba, alone.
	card.focus_x = 0.73
	card.at_x = 0.118
	card.tall = 0.82
	var body := _frame.body
	body.offset_left = SIDE.x * 0.235
	body.offset_top = 70.0
	body.offset_bottom = -50.0
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 10)
	for index: int in TABS.size():
		var tab := SolidKey.create(TABS[index][0], TABS[index][1], _show.bind(index), SolidKey.Tone.PAPER)
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		_tabs.append(tab)
		line.add_child(tab)
	body.add_child(line)
	_rows.size_flags_vertical = SIZE_EXPAND_FILL
	_rows.add_theme_constant_override(&"separation", 0)
	body.add_child(_rows)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override(&"separation", 18)
	var undo := SolidKey.create("Restaurar esta aba", "undo", _restore, SolidKey.Tone.PAPER)
	var done := SolidKey.create("Pronto", "check", close)
	done.custom_minimum_size.y = 64.0
	for key: SolidKey in [undo, done]:
		key.size_flags_horizontal = SIZE_EXPAND_FILL
		key.size_flags_vertical = SIZE_SHRINK_CENTER
		foot.add_child(key)
	body.add_child(foot)
	closed.connect(Preferences.save)
	set_meta(&"tabs", _tabs)


func _ready() -> void:
	super()
	resized.connect(_place)
	_place()
	_show(0)
	land(_frame)


func _place() -> void:
	_frame.position = (size - SIDE) / 2.0 + Vector2(0, 22)


func _show(index: int) -> void:
	_tab = index
	for other: int in _tabs.size():
		_tabs[other].is_on = other == index
	for row: Node in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	match index:
		0: _picture()
		1: _sound()
		_: _game()


func _restore() -> void:
	Preferences.reset([Preferences.PICTURE, Preferences.SOUND, Preferences.GAME][_tab])
	_apply()


func _picture() -> void:
	var monitor := get_window().current_screen
	var native := DisplayServer.screen_get_size(monitor)
	var rate := DisplayServer.screen_get_refresh_rate(monitor)
	_choice("Tela", "screen", ["Janela", "Tela cheia sem borda", "Tela cheia exclusiva"], Preferences.screen, func(index: int) -> void:
		Preferences.screen = index as Preferences.Screen
		_apply())
	if DisplayServer.get_screen_count() > 1:
		var monitors: Array[String] = []
		for index: int in DisplayServer.get_screen_count():
			var side := DisplayServer.screen_get_size(index)
			monitors.append("%d: %d × %d" % [index + 1, side.x, side.y])
		_choice("Monitor", "screen", monitors, monitor, func(index: int) -> void:
			Preferences.monitor = index
			_apply())
	if Preferences.screen == Preferences.Screen.WINDOW:
		var sizes: Array[Vector2i] = WINDOWS.filter(func(side: Vector2i) -> bool: return side.x <= native.x and side.y <= native.y)
		if get_window().size not in sizes:
			sizes.append(get_window().size)
			sizes.sort()
		_choice("Resolução da janela", "resize", sizes.map(func(side: Vector2i) -> String: return "%d × %d" % [side.x, side.y]), sizes.find(get_window().size), func(index: int) -> void:
			Preferences.window_size = sizes[index]
			_apply())
	else:
		_choice("Resolução", "resize", ["%d × %d, a do monitor" % [native.x, native.y]], 0, func(_index: int) -> void: pass).disabled = true
	_choice("Sincronia vertical", "sync", ["Desligada", "Ligada" if rate <= 0.0 else "Ligada, %d Hz do monitor" % roundi(rate)], int(Preferences.vsync), func(index: int) -> void:
		Preferences.vsync = index == 1
		_apply())
	_choice("Limite de quadros", "layers", LIMITS.map(func(limit: int) -> String: return "Sem limite" if limit == 0 else "%d por segundo" % limit), LIMITS.find(Preferences.frame_limit), func(index: int) -> void:
		Preferences.frame_limit = LIMITS[index]
		_apply())
	_choice("Nitidez do tabuleiro", "board", ["Leve, 50%", "Média, 75%", "Total, 100%", "Extra, 150%"], SHARPNESS.find(Preferences.table_sharpness), func(index: int) -> void:
		Preferences.table_sharpness = SHARPNESS[index]
		_apply())
	_choice("Suavização de bordas", "sparkle", ["Desligada", "2×", "4×", "8×"], SMOOTHING.find(Preferences.table_smoothing), func(index: int) -> void:
		Preferences.table_smoothing = SMOOTHING[index] as Viewport.MSAA
		_apply())


func _sound() -> void:
	_slider("Volume geral", "sound", Preferences.volume, func(value: float) -> void: Preferences.volume = value, func() -> void: MenuSounds.play(&"select"))
	# The song itself tells how loud it is.
	_slider("Trilha", "music", Preferences.music_volume, func(value: float) -> void: Preferences.music_volume = value, func() -> void: pass)
	_slider("Menus e botões", "menu", Preferences.menu_volume, func(value: float) -> void: Preferences.menu_volume = value, func() -> void: MenuSounds.play(&"select"))
	_slider("Efeitos da partida", "dice", Preferences.effects_volume, func(value: float) -> void: Preferences.effects_volume = value, func() -> void: Sounds.play(&"cash"))
	if MenuSounds.has_own():
		_choice("Sons dos menus", "star", ["Do jogo", "Os que eu trouxe"], int(Preferences.own_sounds), func(index: int) -> void:
			Preferences.own_sounds = index == 1
			MenuSounds.play(&"confirm"), "Os seus tocam só neste computador.")


func _game() -> void:
	_choice("Boca dos personagens", "gossip", ["Educada", "Leve", "Sem filtro, com palavrão"], Preferences.language,
		func(index: int) -> void: Preferences.language = index, "Só muda o que você lê.")
	_choice("Provocações", "megaphone", ["Desligadas", "Ligadas"], int(Preferences.banter),
		func(index: int) -> void: Preferences.banter = index == 1, "As fotinhos falam quando a mesa demora.")
	_choice("Movimento", "motion", ["Completo", "Reduzido"], int(Preferences.calm),
		func(index: int) -> void: Preferences.calm = index == 1, "Reduzido deixa a câmera quieta.")


## Applies everything and writes the tab again, because one choice changes the others.
func _apply() -> void:
	Preferences.apply(get_window())
	get_tree().call_group(TableView.GROUP, &"sharpen")
	_show.call_deferred(_tab)


func _choice(title: String, icon: String, options: Array, chosen: int, picked: Callable, help := "") -> OptionButton:
	var choice := OptionButton.new()
	for option: String in options:
		choice.add_item(option)
	choice.select(clampi(chosen, 0, options.size() - 1))
	choice.item_selected.connect(picked)
	Field.dress(choice, 17)
	_rows.add_child(SettingRow.create(title, icon, choice, help))
	return choice


func _slider(title: String, icon: String, value: float, change: Callable, sample: Callable) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 12)
	var slider := Gauge.new()
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var amount := Label.new()
	amount.text = "%d%%" % roundi(value * 100.0)
	amount.theme_type_variation = &"Strong"
	amount.custom_minimum_size.x = 52.0
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(next: float) -> void:
		change.call(next)
		amount.text = "%d%%" % roundi(next * 100.0)
		Preferences.apply_sound()
		sample.call())
	line.add_child(slider)
	line.add_child(amount)
	_rows.add_child(SettingRow.create(title, icon, line))
