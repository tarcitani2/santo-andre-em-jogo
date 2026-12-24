class_name Poster
extends Control
## One public offer, painted like a shop poster: who offers, the price in brush ink and the rest.

const LETTERS: Font = preload("res://fonts/cartaz.ttf")
const TEXT: Font = preload("res://fonts/sinalizacao.tres")
const STRONG: Font = preload("res://fonts/sinalizacao_negrito.tres")
const MARGIN := 16.0
const PRICE_SIZE := 58
const TAPE := Color(1, 1, 1, 0.55)

var _buyer := MatchData.NOBODY
var _who := ""
var _price := ""
var _exact := ""
var _extras := ""
var _seed := 0
## 1 is resting on the wall. Below that the poster is still landing.
var _landed := 1.0


static func create(offer: Dictionary, data: MatchData, is_new: bool) -> Poster:
	var poster := Poster.new()
	var gives: Dictionary = offer["terms"]["gives"]
	var change: int = offer["terms"]["receives"]["cash"]
	var cash: int = gives["cash"]
	var streets := data.property_names(gives["properties"])
	poster._buyer = data.member(offer["buyer"]).get("avatar", MatchData.NOBODY)
	poster._who = "%s oferece" % data.player_name(offer["buyer"])
	poster._seed = int(offer["id"]) * 7 + int(offer["buyer"])
	poster._price = GameClient.short_money(cash) if cash > 0 else ("Troca" if not streets.is_empty() else "De graça")
	poster._exact = GameClient.format_money(cash) if cash > 0 else ""
	var lines: Array[String] = []
	if not streets.is_empty():
		lines.append(("mais " if cash > 0 else "por ") + streets)
	if change > 0:
		lines.append("e quer %s de volta" % GameClient.format_money(change))
	poster._extras = "\n".join(lines)
	poster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_new:
		poster._landed = 0.0
	return poster


func _ready() -> void:
	resized.connect(queue_redraw)
	if _landed < 1.0:
		var tween := create_tween()
		tween.tween_method(_land, 0.0, 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _get_minimum_size() -> Vector2:
	var height := 124.0
	if not _extras.is_empty():
		height += STRONG.get_multiline_string_size(_extras, HORIZONTAL_ALIGNMENT_LEFT, 280.0, 17).y + 4.0
	return Vector2(260, height)


func _land(progress: float) -> void:
	_landed = progress
	queue_redraw()


func _draw() -> void:
	var tilt := deg_to_rad([-1.1, 0.9, -0.6, 1.3, -1.4, 0.5][_seed % 6])
	var grow := lerpf(1.35, 1.0, _landed)
	var middle := size / 2.0
	draw_set_transform_matrix(Transform2D(tilt, Vector2.ONE * grow, 0.0, middle) * Transform2D(0.0, -middle))
	var paper := _paper()
	var shadow := PackedVector2Array()
	for point: Vector2 in paper:
		shadow.append(point + Vector2(3, 5) * (1.0 + 3.0 * (1.0 - _landed)))
	draw_colored_polygon(shadow, Color(Palette.ASPHALT, 0.35))
	draw_colored_polygon(paper, Palette.POSTER)
	for corner: Vector2 in [Vector2(12, 3), Vector2(size.x - 52, 1)]:
		draw_colored_polygon(PackedVector2Array([
			corner, corner + Vector2(42, -3), corner + Vector2(43, 9), corner + Vector2(1, 12)]), TAPE)

	Portrait.paint(self, Rect2(MARGIN, 14, 32, 32), _buyer)
	draw_string(STRONG, Vector2(MARGIN + 41, 36), _who, HORIZONTAL_ALIGNMENT_LEFT, size.x - 70, 18, Palette.ASPHALT)
	var room := size.x - MARGIN * 2.0
	var natural := LETTERS.get_string_size(_price, HORIZONTAL_ALIGNMENT_LEFT, -1, PRICE_SIZE).x
	var price_size := int(PRICE_SIZE * minf(1.0, room / natural))
	draw_string(LETTERS, Vector2(MARGIN - 2, 97), _price, HORIZONTAL_ALIGNMENT_LEFT, -1, price_size, Palette.BRUSH)
	if not _exact.is_empty():
		draw_string(TEXT, Vector2(MARGIN, 113), _exact, HORIZONTAL_ALIGNMENT_RIGHT, room, 14, Palette.ASPHALT)
	if not _extras.is_empty():
		draw_multiline_string(STRONG, Vector2(MARGIN, 134), _extras, HORIZONTAL_ALIGNMENT_LEFT, room, 17, -1, Palette.PLATE)


## Hand cut paper: straight enough to read, never perfectly square.
func _paper() -> PackedVector2Array:
	var random := RandomNumberGenerator.new()
	random.seed = _seed
	var points := PackedVector2Array()
	for corner: Vector2 in [Vector2(0, 0), Vector2(0.5, 0), Vector2(1, 0), Vector2(1, 0.5), Vector2(1, 1), Vector2(0.5, 1), Vector2(0, 1), Vector2(0, 0.5)]:
		points.append(Vector2(4, 4) + corner * (size - Vector2(8, 8)) + Vector2(random.randf_range(-2, 2), random.randf_range(-2, 2)))
	return points
