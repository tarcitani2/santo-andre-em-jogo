class_name Grain
extends CanvasLayer
## The tooth of old paper over everything, as in a printed comic. One small tile, made once.

const TILE := 256
const STRENGTH := 0.075

static var _tile: Texture2D


func _ready() -> void:
	var sheet := TextureRect.new()
	sheet.texture = tile()
	sheet.stretch_mode = TextureRect.STRETCH_TILE
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sheet)


## Specks of white and black, almost transparent, to repeat over any paper.
static func tile() -> Texture2D:
	if _tile == null:
		var random := RandomNumberGenerator.new()
		random.seed = 1553
		var speck := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
		for y: int in TILE:
			for x: int in TILE:
				var tooth := random.randfn(0.0, 0.5)
				speck.set_pixel(x, y, Color(Color.WHITE if tooth > 0.0 else Color.BLACK, minf(absf(tooth), 1.6) * STRENGTH))
		_tile = ImageTexture.create_from_image(speck)
	return _tile
