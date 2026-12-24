class_name Wallet
extends Control
## My face, my money and what I am worth. Only this computer sees it.

const STRONG: Font = preload("res://fonts/sinalizacao_negrito.tres")
const TEXT: Font = preload("res://fonts/sinalizacao.tres")
const LETTERS: Font = preload("res://fonts/trilho.ttf")
const CHANGE_SECONDS := 3.2
const FACE := Vector2(72, 84)

var _cash := 0
var _shown := 0.0
var _worth := 0
var _change := 0
var _left := 0.0
var _portrait: Portrait


func _init() -> void:
	custom_minimum_size = Vector2(0, 92)
	mouse_filter = MOUSE_FILTER_IGNORE


func start(data: MatchData) -> void:
	if _portrait != null:
		_portrait.queue_free()
	_portrait = Portrait.create(data.person(data.me), FACE)
	_portrait.position = Vector2(4, 4)
	_portrait.size = FACE
	add_child(_portrait)
	_cash = data.my_cash()
	_shown = _cash
	_worth = data.my_worth()
	_left = 0.0
	queue_redraw()


func refresh(data: MatchData) -> void:
	_worth = data.my_worth()
	if data.my_cash() != _cash:
		_change = data.my_cash() - _cash
		_cash = data.my_cash()
		_left = CHANGE_SECONDS
	queue_redraw()


func _process(delta: float) -> void:
	if _left <= 0.0 and is_equal_approx(_shown, _cash):
		return
	_left = maxf(0.0, _left - delta)
	_shown = _cash if Preferences.calm or absf(_shown - _cash) < 100.0 else lerpf(_shown, _cash, 1.0 - exp(-9.0 * delta))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.INK)
	var left := FACE.x + 18.0
	var room := size.x - left - 12.0
	draw_string(TEXT, Vector2(left, 20), "Na carteira", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("c9cbe0"))
	if _left > 0.0:
		var gained := _change > 0
		var text := ("+ " if gained else "− ") + GameClient.short_money(absi(_change))
		draw_string(STRONG, Vector2(left, 20), text, HORIZONTAL_ALIGNMENT_RIGHT, room, 16, Color(Palette.SIGNED if gained else Color("ff8a7f"), minf(1.0, _left * 2.0)))
	var amount := GameClient.format_money(int(_shown))
	var letters := 31
	while letters > 18 and STRONG.get_string_size(amount, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > room:
		letters -= 1
	draw_string(STRONG, Vector2(left, 53), amount, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Palette.PAPER)
	draw_string(TEXT, Vector2(left, 77), "Patrimônio", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("c9cbe0"))
	draw_string(STRONG, Vector2(left, 77), GameClient.format_money(_worth), HORIZONTAL_ALIGNMENT_RIGHT, room, 15, Palette.PAPER)
