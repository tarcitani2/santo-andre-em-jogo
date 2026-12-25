class_name StreetPlate
extends Control
## The street plate of Santo André, drawn from the real one: kind of street on top, the name,
## a thin line and the neighbourhood on the right. Companies get a plate of ink.

const SIGNAGE: Font = preload("res://fonts/sinalizacao_negrito.tres")
const LETTERS: Font = preload("res://fonts/trilho.ttf")
## The blue of the plates on the corners.
const BLUE := Color("2456a6")

var _kind := ""
var _name := ""
var _place := ""
var _number := ""
var _color := Palette.TRANSIT
var _icon := ""
var _is_street := true


static func create(property: int, data: MatchData, height := 92.0) -> StreetPlate:
	var plate := StreetPlate.new()
	var space := data.deed(property)
	plate._is_street = space["kind"] == "street"
	plate._number = "%02d" % (data.space_of(property) + 1)
	plate._color = data.property_color(property)
	if plate._is_street:
		var full: String = space["name"]
		plate._kind = full.get_slice(" ", 0)
		plate._name = full.trim_prefix(plate._kind + " ")
		plate._place = "B. " + String(data.neighborhood(space["neighborhood"])["name"])
		plate._icon = space["neighborhood"]
	else:
		plate._name = space["name"]
		plate._place = "Companhia"
		plate._icon = space["sector"]
	plate.custom_minimum_size = Vector2(0, height)
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	return plate


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size - Vector2(4, 5))
	draw_rect(Rect2(area.position + Vector2(4, 5), area.size), Palette.INK)
	draw_rect(area, Palette.PAPER)
	draw_rect(area.grow(-3), BLUE if _is_street else Palette.INK)
	var badge := Rect2(area.end - Vector2(area.size.y - 6, area.size.y - 3), Vector2.ONE * (area.size.y - 9))
	draw_rect(badge, _color)
	Icons.draw(self, _icon, badge.grow(-badge.size.x * 0.17), Palette.INK, 2.4)
	var room := area.size.x - badge.size.x - 28.0
	var middle := area.size.y * 0.5
	if _is_street:
		draw_string(SIGNAGE, Vector2(13, area.size.y * 0.25), _kind, HORIZONTAL_ALIGNMENT_LEFT, room, int(area.size.y * 0.16), Palette.PAPER)
	var letters := int(area.size.y * 0.34)
	while letters > 11 and SIGNAGE.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > room:
		letters -= 1
	draw_string(SIGNAGE, Vector2(13, middle + letters * 0.42), _name, HORIZONTAL_ALIGNMENT_LEFT, room + 4, letters, Palette.PAPER)
	draw_rect(Rect2(12, area.size.y * 0.71, room, 1.5), Palette.PAPER)
	var small := int(area.size.y * 0.155)
	draw_string(SIGNAGE, Vector2(13, area.size.y * 0.91), "nº " + _number, HORIZONTAL_ALIGNMENT_LEFT, room, small, Palette.PAPER)
	draw_string(SIGNAGE, Vector2(13, area.size.y * 0.91), _place, HORIZONTAL_ALIGNMENT_RIGHT, room, small, Palette.PAPER)
