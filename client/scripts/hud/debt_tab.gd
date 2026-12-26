class_name DebtTab
extends Button
## Hangs from my card while I owe something: how much in all, and the way to the whole list.

const TALL := 23.0
const LETTERS := 16
const ARROW := 12.0

var _amount := 0


func _init() -> void:
	theme_type_variation = &"BareButton"
	add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	tooltip_text = "Ver suas dívidas"
	size.y = TALL
	for change: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, resized]:
		change.connect(queue_redraw)
	hide()


func owe(amount: int) -> void:
	_amount = amount
	visible = amount > 0
	queue_redraw()


func _draw() -> void:
	var slab := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x - 9.0, TALL - 3.0), Vector2(9.0, TALL - 3.0)])
	Kit.plate(self, slab, Color("e8454b") if is_hovered() else Palette.STRIKE, 2.5, Vector2(3, 3))
	if has_focus(true):
		Kit.edge(self, slab, Palette.SIGNED, 3.0)
	var text := "VOCÊ DEVE %s" % GameClient.short_money(_amount).to_upper()
	var letters := Kit.fit(Kit.UPRIGHT, text, LETTERS, size.x - 44.0)
	draw_string(Kit.UPRIGHT, Vector2(17, 15), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Kit.CREAM)
	var tip := Vector2(size.x - 18.0, (TALL - 3.0) / 2.0)
	draw_polyline(PackedVector2Array([tip + Vector2(-5, -5), tip, tip + Vector2(-5, 5)]), Kit.CREAM, 2.5, true)
