class_name IconKey
extends Button
## A small square key with only a drawing. The tooltip says it in words.

var _icon := ""


static func create(icon_name: String, tip: String, action: Callable) -> IconKey:
	var key := IconKey.new()
	key._icon = icon_name
	key.tooltip_text = tip
	key.theme_type_variation = &"LineButton"
	key.custom_minimum_size = Vector2(36, 34)
	key.pressed.connect(action)
	return key


func _draw() -> void:
	Icons.draw(self, _icon, Rect2(size / 2.0 - Vector2(10, 10), Vector2(20, 20)), Palette.INK, 4.0)
