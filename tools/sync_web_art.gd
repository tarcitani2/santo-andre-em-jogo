extends SceneTree
## Generates lightweight WebP portraits and PWA icons for web/ from client/art/.
## Run: .\dev.cmd web-sync

const MAX_PORTRAIT_SIDE := 160
const WEBP_QUALITY := 0.82
const MAX_ART_BYTES := 3 * 1024 * 1024
const ICON_MARGIN := 0.05
const ICON_SIZES: Dictionary[String, int] = {
	"apple-touch-icon.png": 180,
	"icon-192.png": 192,
	"icon-512.png": 512,
}


func _init() -> void:
	var root := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var cast_path := root.path_join("web/data/cast.json")
	var cast_text := FileAccess.get_file_as_string(cast_path)
	if cast_text.is_empty():
		printerr("Falha ao ler %s. Rode tools/sync_web_catalog.py antes." % cast_path)
		quit(1)
		return
	var parsed: Variant = JSON.parse_string(cast_text)
	if not (parsed is Dictionary):
		printerr("JSON invalido em %s" % cast_path)
		quit(1)
		return
	var cast_data: Dictionary = parsed
	var people: Array = cast_data["people"]
	var reactions: Array = cast_data["reactions"]

	var total_bytes := 0
	var count := 0
	for person: Variant in people:
		var slug: String = person["slug"]
		var dest_dir := root.path_join("web/art/cast").path_join(slug)
		if DirAccess.make_dir_recursive_absolute(dest_dir) != OK:
			printerr("Nao foi possivel criar %s" % dest_dir)
			quit(1)
			return
		for reaction_value: Variant in reactions:
			var reaction := String(reaction_value)
			var src := root.path_join("client/art/fichas").path_join(slug).path_join("%s.png" % reaction)
			var dest := dest_dir.path_join("%s.webp" % reaction)
			var image := Image.load_from_file(src)
			if image == null or image.is_empty():
				printerr("Falha ao carregar %s" % src)
				quit(1)
				return
			_fit_inside(image, MAX_PORTRAIT_SIDE)
			if image.save_webp(dest, true, WEBP_QUALITY) != OK:
				printerr("Falha ao salvar %s" % dest)
				quit(1)
				return
			total_bytes += FileAccess.get_size(dest)
			count += 1

	var icon_count := _build_icons(root)
	if icon_count < 0:
		quit(1)
		return

	var mb := float(total_bytes) / (1024.0 * 1024.0)
	print("Arte web ok: %d retratos (%.2f MB) + %d icones." % [count, mb, icon_count])
	if total_bytes > MAX_ART_BYTES:
		printerr("web/art/ ultrapassou 3 MB: %.2f MB" % mb)
		quit(1)
		return
	quit(0)


func _fit_inside(image: Image, max_side: int) -> void:
	var width := image.get_width()
	var height := image.get_height()
	var largest := maxi(width, height)
	if largest <= max_side:
		return
	var ratio := float(max_side) / float(largest)
	var new_w := maxi(1, roundi(float(width) * ratio))
	var new_h := maxi(1, roundi(float(height) * ratio))
	image.resize(new_w, new_h, Image.INTERPOLATE_LANCZOS)


func _build_icons(root: String) -> int:
	var crest_path := root.path_join("client/art/crest.png")
	var crest := Image.load_from_file(crest_path)
	if crest == null or crest.is_empty():
		printerr("Falha ao carregar %s" % crest_path)
		return -1
	crest = crest.get_region(crest.get_used_rect())
	var icons_dir := root.path_join("web/icons")
	if DirAccess.make_dir_recursive_absolute(icons_dir) != OK:
		printerr("Nao foi possivel criar %s" % icons_dir)
		return -1
	var count := 0
	for filename: String in ICON_SIZES.keys():
		var side: int = ICON_SIZES[filename]
		var icon := _draw_icon(crest, side)
		var dest := icons_dir.path_join(filename)
		if icon.save_png(dest) != OK:
			printerr("Falha ao salvar %s" % dest)
			return -1
		count += 1
	return count


func _draw_icon(crest: Image, side: int) -> Image:
	var whole := int(float(crest.get_height()) / (1.0 - 2.0 * ICON_MARGIN))
	var icon := Image.create_empty(whole, whole, false, Image.FORMAT_RGBA8)
	icon.fill(Color.BLACK)
	var offset := (Vector2i(whole, whole) - crest.get_size()) / 2
	icon.blend_rect(crest, Rect2i(Vector2i.ZERO, crest.get_size()), offset)
	icon.resize(side, side, Image.INTERPOLATE_LANCZOS)
	return icon
