class_name MomentBar
extends HBoxContainer
## The one row where something is asked of me: a message, the clock of a dispute and at most two
## keys, side by side. Being a row, nothing in it can cover anything else, and the widest it can be
## still fits the narrowest window.

const MAIN_LETTERS := 25
const MAIN_TALL := 62.0
const SECOND_LETTERS := 17
const SECOND_TALL := 50.0
const MAIN_MOST := 288.0
const SECOND_MOST := 214.0

var slip := Slip.new()
var clock := Countdown.new()
var main_key := SolidKey.create("", "dice", func() -> void: pass)
var second_key := SolidKey.create("", "back", func() -> void: pass, SolidKey.Tone.PAPER)

var _hint := ""
var _notice := ""
var _notice_grave := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	alignment = ALIGNMENT_CENTER
	main_key.is_dressed = true
	add_theme_constant_override(&"separation", 12)
	for part: Control in [slip, clock, main_key, second_key]:
		part.size_flags_vertical = SIZE_SHRINK_CENTER
		part.hide()
		add_child(part)


## Puts a word and a meaning on a key, or hides it when the word is empty.
func set_key(key: SolidKey, word: String, icon_name := "", tone := SolidKey.Tone.GOLD) -> void:
	key.visible = not word.is_empty()
	key.word = word.to_upper()
	key.icon_title = icon_name
	key.tone = tone
	if key == main_key:
		key.hug(MAIN_LETTERS, MAIN_TALL, MAIN_MOST)
	else:
		key.hug(SECOND_LETTERS, SECOND_TALL, SECOND_MOST)
	_write()


func hint(text: String) -> void:
	_hint = text
	_write()


## Takes the place of the hint until it is over: a pause, or why a command was refused.
func notice(text: String, grave := false) -> void:
	_notice = text
	_notice_grave = grave
	_write()


func _write() -> void:
	var is_alone := not (clock.visible or main_key.visible or second_key.visible)
	var has_notice := not _notice.is_empty()
	slip.say(_notice if has_notice else _hint, Slip.Tone.GRAVE if has_notice and _notice_grave else Slip.Tone.PLAIN, is_alone)
