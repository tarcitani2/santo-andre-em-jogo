class_name RingTokens
extends Control
## Small faces that walk on the border of the screen.

const SIDE := 27.0
const LETTERS: Font = preload("res://fonts/trilho.ttf")

var ring: Ring

var _data: MatchData
## Where each token is, in spaces. A fraction means it is between two of them.
var _places: Dictionary[int, float] = {}
var _tweens: Dictionary[int, Tween] = {}


func start(data: MatchData) -> void:
	_data = data
	_places.clear()
	for player: Dictionary in data.view["players"]:
		_places[player["id"]] = float(player["position"])
	queue_redraw()


func refresh(data: MatchData) -> void:
	_data = data
	for player: Dictionary in data.view["players"]:
		var id: int = player["id"]
		if not (_tweens.has(id) and _tweens[id].is_running()):
			_places[id] = float(player["position"])
	queue_redraw()


func walk(player: int, from: int, to: int, seconds: float, backwards: bool) -> void:
	var count := ring.circuit().count
	var steps := posmod(from - to if backwards else to - from, count)
	if steps == 0:
		steps = count
	if _tweens.has(player):
		_tweens[player].kill()
	_places[player] = float(from)
	_tweens[player] = create_tween()
	_tweens[player].tween_method(_move.bind(player), float(from), float(from - steps if backwards else from + steps), seconds)


func _move(place: float, player: int) -> void:
	_places[player] = place
	queue_redraw()


func _draw() -> void:
	if _data == null or ring.circuit() == null:
		return
	var crowd: Dictionary[int, int] = {}
	for player: Dictionary in _data.view["players"]:
		var id: int = player["id"]
		if player["bankrupt"]:
			continue
		var place := _places[id]
		var space := floori(place)
		var center := ring.cell_rect(space).get_center().lerp(ring.cell_rect(space + 1).get_center(), place - space)
		# People on the same space make a small pile towards the window.
		var order: int = crowd.get(posmod(roundi(place), ring.circuit().count), 0)
		crowd[posmod(roundi(place), ring.circuit().count)] = order + 1
		var hop := absf(sin((place - space) * PI)) * 7.0
		_draw_token(center + Vector2(-14 + (order % 3) * 15, -4 + (order / 3) * 15 - hop), id)


func _draw_token(center: Vector2, id: int) -> void:
	var in_turn := id == _data.turn()
	var half := SIDE * (0.6 if in_turn else 0.5)
	var lean := half * 0.22
	var shape := PackedVector2Array([center + Vector2(-half + lean, -half), center + Vector2(half + lean, -half), center + Vector2(half - lean, half), center + Vector2(-half - lean, half)])
	draw_colored_polygon(Transform2D(0.0, Vector2(2.5, 3)) * shape, Palette.INK)
	draw_colored_polygon(shape, _data.player_color(id))
	draw_polyline(shape + PackedVector2Array([shape[0]]), Palette.PAPER if in_turn else Palette.INK, 2.5, true)
	var letters := int(half * 1.45)
	draw_string(LETTERS, center + Vector2(-half, letters * 0.36), _data.player_name(id).left(1).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, half * 2.0, letters, Palette.PAPER)
