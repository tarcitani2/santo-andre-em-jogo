class_name PeopleStrip
extends HBoxContainer
## Everybody at the table, standing at the foot of the window. Whoever has the turn steps up.

signal person_pressed(player: int)

const CHIP := Vector2(118, 58)
const RAISE := 12.0


func _init() -> void:
	add_theme_constant_override("separation", 5)
	mouse_filter = MOUSE_FILTER_IGNORE


func start(data: MatchData) -> void:
	for chip: Node in get_children():
		remove_child(chip)
		chip.queue_free()
	for player: Dictionary in data.view["players"]:
		var chip := Chip.new()
		add_child(chip)
		chip.setup(data, player["id"])
		chip.pressed.connect(person_pressed.emit.bind(int(player["id"])))
	refresh(data)


func refresh(data: MatchData) -> void:
	for chip: Chip in get_children():
		chip.refresh(data)


class Chip:
	extends Button

	const STRONG: Font = preload("res://fonts/sinalizacao_negrito.tres")
	const TIGHT: Font = preload("res://fonts/sinalizacao_estreita.tres")

	var _id := MatchData.NOBODY
	var _portrait: Portrait
	var _name := ""
	var _note := ""
	var _color := Palette.NEUTRAL
	var _in_turn := false
	var _jailed := false
	var _cards := 0

	func setup(data: MatchData, id: int) -> void:
		_id = id
		theme_type_variation = &"BareButton"
		size_flags_horizontal = SIZE_EXPAND_FILL
		custom_minimum_size = CHIP + Vector2(0, RAISE)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		_name = "Você" if id == data.me else data.player_name(id)
		_color = data.player_color(id)
		tooltip_text = "Ver %s" % data.player_name(id)
		_portrait = Portrait.create(data.person(id), Vector2(46, 54))
		_portrait.border = 2.5
		_portrait.size = Vector2(46, 54)
		add_child(_portrait)

	func refresh(data: MatchData) -> void:
		var player := data.player(_id)
		var is_away := not data.is_connected_now(_id)
		_in_turn = _id == data.turn()
		_jailed = player.get("jailed") != null
		_cards = 0
		if player["bankrupt"]:
			_note = "Saiu" if player.get("removed", false) else "Faliu"
		elif is_away:
			_note = "Sem conexão"
		elif _jailed:
			_note = "Preso"
		else:
			_note = GoalsText.titles(data.properties_of(_id).size())
			_cards = player.get("cards", 0)
		_portrait.position = Vector2(3, (0.0 if _in_turn else RAISE) + 2.0)
		_portrait.faded = player["bankrupt"] or is_away
		queue_redraw()

	func _draw() -> void:
		var top := 0.0 if _in_turn else RAISE
		var ground := Palette.CLOCK if _in_turn else (Palette.SLATE if is_hovered() else Palette.INK)
		var ink := Palette.INK if _in_turn else Palette.PAPER
		draw_rect(Rect2(0, top, size.x, size.y - top), ground)
		draw_rect(Rect2(0, size.y - 5, size.x, 5), _color)
		var room := size.x - 58.0
		draw_string(STRONG, Vector2(55, top + 23), _name, HORIZONTAL_ALIGNMENT_LEFT, room, 16, ink)
		draw_string(TIGHT, Vector2(55, top + 42), _note, HORIZONTAL_ALIGNMENT_LEFT, room, 13, ink)
		# How many cards are in the hand is public. Which ones, never.
		for card: int in _cards:
			draw_set_transform(Vector2(size.x - 13.0 - card * 7.0, top + 15.0), 0.14)
			draw_rect(Rect2(-5, -7, 10, 14), Palette.PAPER)
			draw_rect(Rect2(-5, -7, 10, 14), Palette.INK, false, 2.0)
		draw_set_transform(Vector2.ZERO)
		if _jailed:
			for bar: int in 4:
				draw_rect(Rect2(9 + bar * 10, top + 4, 3, 50), Palette.INK)
