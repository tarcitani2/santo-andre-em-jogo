class_name Wallet
extends Control
## My face, my money and what I am worth. Only this computer sees it.

const TALL := 96.0
const CHANGE_SECONDS := 3.2
const FACE := Vector2(76, 80)

var _cash := 0
var _shown := 0.0
var _worth := 0
var _change := 0
var _left := 0.0
var _face := Portrait.create(-1, FACE)
var _amount := GildedText.create(31)


func _init() -> void:
	custom_minimum_size = Vector2(0, TALL)
	mouse_filter = MOUSE_FILTER_IGNORE
	_face.position = Vector2(8, 8)
	_face.size = FACE
	add_child(_face)
	_amount.position = Vector2(FACE.x + 17.0, 27)
	add_child(_amount)
	resized.connect(func() -> void: _amount.size = Vector2(size.x - _amount.position.x - 8.0, 40))


func start(data: MatchData) -> void:
	_face.character = data.character(data.me)
	_cash = data.my_cash()
	_shown = _cash
	_worth = data.my_worth()
	_left = 0.0
	_write()


func refresh(data: MatchData) -> void:
	_worth = data.my_worth()
	if data.my_cash() != _cash:
		_change = data.my_cash() - _cash
		_cash = data.my_cash()
		_left = CHANGE_SECONDS
	_write()


func _process(delta: float) -> void:
	if _left <= 0.0 and is_equal_approx(_shown, _cash):
		return
	_left = maxf(0.0, _left - delta)
	_shown = _cash if Preferences.calm or absf(_shown - _cash) < 100.0 else lerpf(_shown, _cash, 1.0 - exp(-9.0 * delta))
	_write()


func _write() -> void:
	_amount.text = GameClient.format_money(int(_shown))
	queue_redraw()


func _draw() -> void:
	Kit.plate(self, Kit.box(Rect2(0, 0, size.x - 5.0, TALL)), Kit.CREAM)
	var left := FACE.x + 20.0
	var room := size.x - left - 18.0
	draw_string(Kit.UPRIGHT, Vector2(left, 25), "NA CARTEIRA", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.INK)
	if _left > 0.0:
		var gained := _change > 0
		var text := ("+" if gained else "−") + GameClient.short_money(absi(_change))
		draw_string(Kit.UPRIGHT, Vector2(left, 25), text, HORIZONTAL_ALIGNMENT_RIGHT, room, 17, Color(Color("1f7f5f") if gained else Palette.STRIKE, minf(1.0, _left * 2.0)))
	var worth := "PATRIMÔNIO: %s" % GameClient.format_money(_worth)
	draw_string(Kit.UPRIGHT, Vector2(left, 85), worth, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fit(Kit.UPRIGHT, worth, 15, room), Palette.INK)
