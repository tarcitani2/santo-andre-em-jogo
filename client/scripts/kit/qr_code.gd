class_name QrCode
extends TextureRect
## Offline QR Code rendered from the Rust bridge matrix with a crisp quiet zone.

const QUIET_MODULES := 4


static func create(side := 220.0) -> QrCode:
	var node := QrCode.new()
	node.custom_minimum_size = Vector2(side, side)
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return node


func show_text(text: String) -> bool:
	var data := GameClient.qr_matrix(text)
	if data.is_empty():
		texture = null
		return false
	var matrix_size: int = int(data["size"])
	var modules: PackedByteArray = data["modules"]
	var full := matrix_size + QUIET_MODULES * 2
	var image := Image.create_empty(full, full, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	for row: int in matrix_size:
		for col: int in matrix_size:
			if modules[row * matrix_size + col] == 1:
				image.set_pixel(col + QUIET_MODULES, row + QUIET_MODULES, Palette.INK)
	texture = ImageTexture.create_from_image(image)
	return true
