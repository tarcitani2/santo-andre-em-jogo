class_name PeopleStrip
extends VBoxContainer
## Everybody at the table, in a column beside the board. Whoever has the turn steps forward.

signal person_pressed(player: int)

const CHIP := Vector2(202, 58)
## How far the card of whoever has the turn steps toward the board.
const STEP := 7.0
const FACE := 46.0


func _init() -> void:
	add_theme_constant_override("separation", 12)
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

	var _id := MatchData.NOBODY
	var _portrait: Portrait
	var _front := Control.new()
	var _name := ""
	var _note := ""
	var _color := Palette.NEUTRAL
	var _in_turn := false
	var _jailed := false
	var _cards := 0

	func setup(data: MatchData, id: int) -> void:
		_id = id
		theme_type_variation = &"BareButton"
		custom_minimum_size = CHIP
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		_name = "Você" if id == data.me else data.player_name(id)
		_color = data.player_color(id)
		tooltip_text = "Ver %s" % data.player_name(id)
		_portrait = Portrait.create(data.character(id), Vector2.ONE * FACE)
		_portrait.border = 2.5
		_portrait.size = Vector2.ONE * FACE
		add_child(_portrait)
		# Over the face, so it is drawn by a child that comes after it.
		_front.mouse_filter = MOUSE_FILTER_IGNORE
		_front.set_anchors_preset(PRESET_FULL_RECT)
		_front.draw.connect(_draw_front)
		add_child(_front)

	func refresh(data: MatchData) -> void:
		var player := data.player(_id)
		var is_away := not data.is_connected_now(_id)
		_in_turn = _id == data.turn()
		_jailed = player.get("jailed") != null
		_cards = 0
		if player["bankrupt"]:
			_note = "Saiu" if player.get("removed", false) else "Faliu"
		elif is_away:
			_note = "Caiu"
		elif _jailed:
			_note = "Na prisão"
		else:
			_note = GoalsText.titles(data.properties_of(_id).size())
			_cards = player.get("cards", 0)
		_portrait.position = Vector2((STEP if _in_turn else 0.0) + 6.0, 6.0)
		_portrait.faded = player["bankrupt"] or is_away
		queue_redraw()
		_front.queue_redraw()

	func _draw() -> void:
		var card := Rect2(STEP if _in_turn else 0.0, 0, size.x - STEP - 5.0, size.y)
		if _in_turn:
			for ring: int in 4:
				draw_rect(card.grow(3.0 + ring * 2.0), Color(Kit.GOLD_LIGHT, 0.34 - ring * 0.075))
		var ground := Palette.CLOCK if _in_turn else (Kit.GOLD_LIGHT if is_hovered() else Kit.CREAM)
		Kit.plate(self, Kit.box(card), ground, 3.0, Vector2(4, 5))
		draw_rect(Rect2(card.end.x - 11, 1.5, 9.5, card.size.y - 3), _color)
		draw_rect(Rect2(card.end.x - 13, 0, 2, card.size.y), Palette.INK)
		var left := card.position.x + FACE + 15.0
		var room := card.end.x - 18.0 - left
		var title := _name.to_upper()
		draw_string(Kit.UPRIGHT, Vector2(left, 27), title, HORIZONTAL_ALIGNMENT_LEFT, room, Kit.fit(Kit.UPRIGHT, title, 20, room), Palette.INK)
		draw_string(Kit.STRONG, Vector2(left, 46), _note, HORIZONTAL_ALIGNMENT_LEFT, room, 14, Palette.INK)
		# How many cards are in the hand is public. Which ones, never.
		for item: int in mini(_cards, 5):
			draw_set_transform(Vector2(card.end.x - 23.0 - item * 7.0, 41.0), 0.14)
			draw_rect(Rect2(-5, -7, 10, 14), Palette.STRIKE)
			draw_rect(Rect2(-5, -7, 10, 14), Palette.INK, false, 2.0)
		draw_set_transform(Vector2.ZERO)
		if has_focus(true):
			draw_rect(card.grow(1.0), Palette.SIGNED, false, 3.0)

	func _draw_front() -> void:
		var left := _portrait.position.x
		if _jailed:
			for bar: int in 4:
				_front.draw_rect(Rect2(left + 5 + bar * 11, 6, 3, FACE), Palette.INK)
		if _in_turn:
			var tag := Kit.slab(Rect2(left + 4, size.y - 15, 40, 19), 3.0)
			Kit.plate(_front, tag, Palette.CLOCK, 2.0, Vector2(1, 2))
			_front.draw_string(Kit.UPRIGHT, Vector2(left + 4, size.y - 0.5), "VEZ", HORIZONTAL_ALIGNMENT_CENTER, 40, 14, Palette.INK)
