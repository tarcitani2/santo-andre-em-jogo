class_name StandingRow
extends Control
## One person in the final standings: place, face, name, how many titles and how much it all is
## worth. The winner is larger and gold.

const TALL := 52.0
const WINNER_TALL := 66.0

var _place := 1
var _name := ""
var _titles := ""
var _worth := ""
var _is_out := false


static func create(place: int, standing: Dictionary, data: MatchData) -> StandingRow:
	var row := StandingRow.new()
	var id: int = standing["player"]
	row._place = place
	row._name = data.player_name(id).to_upper()
	row._is_out = standing["bankrupt"]
	row._titles = "Faliu" if row._is_out else GoalsText.titles(standing["streets"])
	row._worth = GameClient.format_money(standing["net_worth"])
	row.custom_minimum_size.y = row._tall()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	var face := Portrait.create(data.character(id), Vector2(row._tall() - 2.0, row._tall() - 8.0))
	face.slant = 7.0
	face.faded = row._is_out
	face.pose = &"loss" if row._is_out else (&"smug" if place == 1 else Cast.CALM)
	face.position = Vector2(46, 0)
	face.size = face.custom_minimum_size
	row.add_child(face)
	return row


## Comes in after the ones above it.
func enter(delay: float) -> void:
	if Preferences.calm:
		return
	modulate.a = 0.0
	scale = Vector2(1.12, 1.12)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 1.0, 0.12).set_delay(delay)
	tween.tween_property(self, "scale", Vector2.ONE, 0.28).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _tall() -> float:
	return WINNER_TALL if _place == 1 else TALL


func _draw() -> void:
	pivot_offset = size / 2.0
	var tall := size.y - 8.0
	var is_winner := _place == 1
	var ground := Palette.CLOCK if is_winner else (Color("d5c4a2") if _is_out else Kit.CREAM)
	Kit.plate(self, Kit.slab(Rect2(0, 0, size.x - 4.0, tall), 8.0), ground, 3.0, Vector2(3, 5))
	draw_colored_polygon(Kit.slab(Rect2(0, 0, 54, tall), 8.0), Palette.INK)
	draw_string(Kit.UPRIGHT, Vector2(0, tall / 2.0 + 9.0), "%dº" % _place, HORIZONTAL_ALIGNMENT_CENTER, 50, 25, Palette.CLOCK if is_winner else Kit.CREAM)
	var left := 46.0 + _tall() + 8.0
	var letters := 27 if is_winner else 22
	var worth_wide := Kit.wide(Kit.UPRIGHT, _worth, letters - 2)
	var right := size.x - 18.0 - worth_wide
	var room := right - left - 10.0
	draw_string(Kit.UPRIGHT, Vector2(left, tall / 2.0 + 2.0), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fit(Kit.UPRIGHT, _name, letters, room), Palette.INK)
	draw_string(Kit.STRONG, Vector2(left, tall / 2.0 + 18.0), _titles, HORIZONTAL_ALIGNMENT_LEFT, room, 14, Palette.DEBT if _is_out else Color(Palette.INK, 0.8))
	draw_string(Kit.UPRIGHT, Vector2(right, tall / 2.0 + letters * 0.34), _worth, HORIZONTAL_ALIGNMENT_LEFT, -1, letters - 2, Palette.INK)
