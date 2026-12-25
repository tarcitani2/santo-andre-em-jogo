class_name RoomForm
extends Frame
## What the two forms of the menu share: who I am, the key that goes ahead and the notices.

## Something to tell under the form. Empty takes the notice away.
signal told(text: String)

const SIDE := Vector2(608, 566)
const DEFAULT_PORT := 40240

var player_name: LineEdit
var main_key: SolidKey


func _init() -> void:
	player_name = line(Preferences.player_name, 16)


static func line(value: String, longest: int, hint := "", is_secret := false) -> LineEdit:
	var input := LineEdit.new()
	input.text = value
	input.max_length = longest
	input.placeholder_text = hint
	input.secret = is_secret
	return input


func set_busy(is_busy: bool) -> void:
	main_key.disabled = is_busy
	main_key.queue_redraw()


## The table has to call me something, and it is remembered for next time.
func has_name() -> bool:
	var typed := player_name.text.strip_edges()
	if typed.is_empty():
		told.emit("Diga primeiro como a mesa vai chamar você.")
		player_name.grab_focus()
		return false
	Preferences.player_name = typed
	Preferences.save()
	return true


## Fields side by side.
static func pair(first: Field, second: Field) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	row.add_child(first)
	row.add_child(second)
	return row


static func gap() -> Control:
	var space := Control.new()
	space.size_flags_vertical = SIZE_EXPAND_FILL
	space.mouse_filter = MOUSE_FILTER_IGNORE
	return space
