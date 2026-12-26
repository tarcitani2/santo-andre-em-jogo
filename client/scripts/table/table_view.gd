class_name TableView
extends TextureRect
## The table on the screen: draws the 3D in real pixels and turns the mouse into spaces. The wheel
## brings it closer and the right button drags it then.

signal space_pressed(space: int)

## Who has to hear that the sharpness changed: `call_group(TableView.GROUP, "sharpen")`.
const GROUP := &"table_view"
const WHEEL: Dictionary[int, float] = {MOUSE_BUTTON_WHEEL_UP: 1.0, MOUSE_BUTTON_WHEEL_DOWN: -1.0}

var table := Table.new()
var decor := TableDecor.new()

## Part of this control that the board has to fill, in interface units.
var _board_area := Rect2()
var _viewport := SubViewport.new()
var _hover := MatchData.NOBODY
var _data: MatchData


func _ready() -> void:
	expand_mode = EXPAND_IGNORE_SIZE
	_viewport.own_world_3d = true
	_viewport.handle_input_locally = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	_viewport.add_child(table)
	add_child(_viewport)
	add_child(decor)
	texture = _viewport.get_texture()
	resized.connect(_fit)
	add_to_group(GROUP)
	get_viewport().size_changed.connect(_fit)
	mouse_exited.connect(func() -> void: _set_hover(MatchData.NOBODY))
	_fit()


func _process(delta: float) -> void:
	decor.closeness = move_toward(decor.closeness, 1.0 if table.is_zoomed() else 0.0, delta * 5.0)


func start(data: MatchData) -> void:
	_data = data
	_hover = MatchData.NOBODY
	table.build(data)
	# The day may have changed since the last match.
	decor.dress()
	_fit()


func refresh(data: MatchData, focus: int) -> void:
	_data = data
	table.refresh(data, focus)


## Where the board goes. It jumps there, or glides.
func place_board(area: Rect2, glides: bool) -> void:
	_board_area = area
	_fit(glides)


func sharpen() -> void:
	_fit()


## Pixels of the table for each unit of the interface.
func _zoom() -> Vector2:
	return get_viewport().get_stretch_transform().get_scale() * Preferences.table_sharpness


func _fit(glides := false) -> void:
	var zoom := _zoom()
	_viewport.msaa_3d = Preferences.table_smoothing
	_viewport.size = Vector2i((size * zoom).round()).max(Vector2i(2, 2))
	table.fit(Rect2(_board_area.position * zoom, _board_area.size * zoom), glides)
	decor.make_room(Transform2D.IDENTITY.scaled(Vector2.ONE / zoom) * table.outline())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if motion.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			table.drag((motion.position - motion.relative) * _zoom(), motion.position * _zoom())
		_set_hover(_space_at(motion.position))
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		var space := _space_at(button.position)
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT and space != MatchData.NOBODY:
			space_pressed.emit(space)
			accept_event()
		elif button.pressed and WHEEL.has(button.button_index):
			table.zoom(WHEEL[button.button_index] * maxf(button.factor, 0.2), button.position * _zoom())
			accept_event()


func _get_tooltip(at: Vector2) -> String:
	var space := _space_at(at)
	return "" if space == MatchData.NOBODY or _data == null else _data.space_name(space)


func _space_at(point: Vector2) -> int:
	return table.space_at(point * _zoom())


func _set_hover(space: int) -> void:
	if space != _hover:
		_hover = space
		mouse_default_cursor_shape = CURSOR_ARROW if space == MatchData.NOBODY else CURSOR_POINTING_HAND
		table.set_hover(space)
