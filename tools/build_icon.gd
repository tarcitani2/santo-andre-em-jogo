extends SceneTree
## Puts the white crest on black, as the owner drew it, and writes the icon of the game, of its
## window and of the installer. To change them, change client/art/crest.png.
## Run: .\dev.cmd art

const CREST := "res://art/crest.png"
const ICON := "res://icon.png"
const WINDOWS_ICON := "res://icon.ico"
const SIZES: Array[int] = [256, 128, 64, 48, 32, 24, 16]
## Black around the crest, as a share of the side. Small icons have no pixel to spare.
const MARGIN := 0.05
const SMALL_MARGIN := 0.0
const SMALL := 32


func _init() -> void:
	var crest := Image.load_from_file(ProjectSettings.globalize_path(CREST))
	crest = crest.get_region(crest.get_used_rect())
	var pictures: Array[PackedByteArray] = []
	for side: int in SIZES:
		pictures.append(_draw(crest, side).save_png_to_buffer())
	_store(ICON, pictures[0])
	_store(WINDOWS_ICON, _ico(pictures))
	print("%s e %s" % [ICON, WINDOWS_ICON])
	quit()


func _draw(crest: Image, side: int) -> Image:
	var margin := SMALL_MARGIN if side <= SMALL else MARGIN
	var whole := int(crest.get_height() / (1.0 - 2.0 * margin))
	var icon := Image.create_empty(whole, whole, false, Image.FORMAT_RGBA8)
	icon.fill(Color.BLACK)
	icon.blend_rect(crest, Rect2i(Vector2i.ZERO, crest.get_size()), (Vector2i(whole, whole) - crest.get_size()) / 2)
	icon.resize(side, side, Image.INTERPOLATE_LANCZOS)
	return icon


func _ico(pictures: Array[PackedByteArray]) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	for value: int in [0, 1, pictures.size()]:
		out.put_u16(value)
	var start := 6 + pictures.size() * 16
	for index: int in pictures.size():
		for value: int in [SIZES[index] % 256, SIZES[index] % 256, 0, 0]:
			out.put_u8(value)
		out.put_u16(1)
		out.put_u16(32)
		out.put_u32(pictures[index].size())
		out.put_u32(start)
		start += pictures[index].size()
	for picture: PackedByteArray in pictures:
		out.put_data(picture)
	return out.data_array


func _store(path: String, content: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(content)
	file.close()
