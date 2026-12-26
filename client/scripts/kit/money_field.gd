class_name MoneyField
extends HBoxContainer
## An amount in whole reais. What is typed is written as money at once, digit by digit, and any
## amount is accepted. The keys at the sides take from it and add to it.

signal changed

const TALL := 38.0
const CENTS := 100
const THOUSAND := 1000 * CENTS
const ARROW_STEP := 10 * THOUSAND
## No more digits than this, so nobody leaves what the server can count.
const MOST_DIGITS := 10
const MOST := 9_999_999_999 * CENTS
const NO_LIMIT := -1
const LETTERS := 18

var cents := 0:
	set(value):
		cents = clampi(value, 0, MOST)
		_write()
		changed.emit()
## What this person really has. Above it the amount turns red and `is_over` says so.
var limit := NO_LIMIT:
	set(value):
		limit = value
		_paint()

var _input := LineEdit.new()
## The last key was Delete, which erases to the right.
var _goes_right := false
## A comma was typed. What comes after it are cents, and here there are none.
var _in_cents := false


static func create(amount: int, steps: Array[int] = [50, 100]) -> MoneyField:
	var field := MoneyField.new()
	field.add_theme_constant_override(&"separation", 4)
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	for index: int in range(steps.size() - 1, -1, -1):
		field.add_child(field._key(-steps[index]))
	var input := field._input
	input.size_flags_horizontal = SIZE_EXPAND_FILL
	input.custom_minimum_size = Vector2(132, TALL)
	input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	input.select_all_on_focus = true
	input.context_menu_enabled = false
	input.tooltip_text = "Digite o valor inteiro, em reais"
	input.text_changed.connect(field._read)
	input.gui_input.connect(field._listen)
	Field.dress(input, LETTERS)
	field.add_child(input)
	for step: int in steps:
		field.add_child(field._key(step))
	field.cents = amount
	return field


func is_over() -> bool:
	return limit != NO_LIMIT and cents > limit


func focus() -> void:
	_input.grab_focus()


func _key(step: int) -> SolidKey:
	var key := SolidKey.create("%s%d" % ["+" if step > 0 else "-", absi(step)], "", func() -> void: cents += step * THOUSAND, SolidKey.Tone.PAPER)
	key.custom_minimum_size = Vector2(56 if absi(step) < 100 else 66, TALL + 4.0)
	key.tooltip_text = "%s R$ %d mil" % ["Mais" if step > 0 else "Menos", absi(step)]
	return key


## Keeps only the digits and puts the cursor back after the same one.
func _read(text: String) -> void:
	var digits := _digits(text.get_slice(",", 0))
	var after := mini(_digits(text.substr(_input.caret_column)).length(), digits.length())
	if text.length() < _shown().length() and digits == str(cents / CENTS):
		# Only a point was erased. The digit beside it goes instead, or the cursor would stop there.
		var gone := digits.length() - after - (0 if _goes_right else 1)
		if gone >= 0 and gone < digits.length():
			digits = digits.erase(gone)
			after -= 1 if _goes_right else 0
	cents = int(digits.left(MOST_DIGITS)) * CENTS
	var column := _input.text.length()
	while column > 0 and after > 0:
		column -= 1
		if _input.text[column].is_valid_int():
			after -= 1
	_input.caret_column = column


func _listen(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed:
		var letter := String.chr(key.unicode) if key.unicode > 0 else ""
		_goes_right = key.keycode == KEY_DELETE
		if letter == ",":
			_in_cents = true
		elif not letter.is_valid_int():
			_in_cents = false
		if _in_cents:
			_input.accept_event()
			return
	var step := 0
	if event.is_action_pressed(&"ui_up", true):
		step = ARROW_STEP
	elif event.is_action_pressed(&"ui_down", true):
		step = -ARROW_STEP
	if step != 0:
		cents += step
		_input.accept_event()


func _write() -> void:
	_input.text = _shown()
	_paint()


## The amount as it stands on the line.
func _shown() -> String:
	var digits := str(cents / CENTS)
	for place: int in range(digits.length() - 3, 0, -3):
		digits = digits.insert(place, ".")
	return "R$ " + digits


func _paint() -> void:
	var ink := Palette.DEBT if is_over() else Palette.INK
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color"]:
		_input.add_theme_color_override(state, ink)


static func _digits(text: String) -> String:
	var found := ""
	for letter: String in text:
		if letter.is_valid_int():
			found += letter
	return found
