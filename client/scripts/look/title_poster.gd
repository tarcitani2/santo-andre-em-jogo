class_name TitlePoster
extends Control
## The name of the game as a hand painted poster on the menu.

const LETTERS: Font = preload("res://fonts/cartaz.ttf")
const TEXT: Font = preload("res://fonts/sinalizacao_negrito.tres")
const TILT := -0.045
const PAPER := Vector2(640, 336)
const MARGIN := 34.0


func _ready() -> void:
	custom_minimum_size = PAPER + Vector2(20, 40)
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_set_transform(Vector2(6, 40), TILT)
	var paper := PackedVector2Array([Vector2(0, 5), Vector2(300, 0), Vector2(PAPER.x, 7), Vector2(PAPER.x - 4, 170), Vector2(PAPER.x + 2, PAPER.y - 4), Vector2(320, PAPER.y + 2), Vector2(3, PAPER.y - 3), Vector2(-3, 150)])
	draw_set_transform(Vector2(14, 52), TILT)
	draw_colored_polygon(paper, Color(Palette.ASPHALT, 0.38))
	draw_set_transform(Vector2(6, 40), TILT)
	draw_colored_polygon(paper, Palette.POSTER)
	for corner: Vector2 in [Vector2(-22, -6), Vector2(PAPER.x - 58, -8)]:
		draw_colored_polygon(PackedVector2Array([corner + Vector2(0, 14), corner + Vector2(72, 0), corner + Vector2(78, 22), corner + Vector2(6, 36)]), Color(1, 1, 1, 0.6))
	# The name of the city fills the paper from edge to edge, as sign painters do.
	var natural := LETTERS.get_string_size("Santo André", HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x
	var letters := int(100.0 * (PAPER.x - MARGIN * 2.0) / natural)
	draw_string(LETTERS, Vector2(MARGIN, 134), "Santo André", HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Palette.BRUSH)
	draw_string(LETTERS, Vector2(MARGIN + 2, 240), "em jogo", HORIZONTAL_ALIGNMENT_LEFT, -1, 112, Palette.PLATE)
	draw_multiline_string(TEXT, Vector2(MARGIN + 2, 282), "Compre ruas, feche negócio com os amigos\ne corra: em dez segundos alguém paga mais.", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, -1, Palette.ASPHALT)
