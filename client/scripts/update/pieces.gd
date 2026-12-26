class_name Pieces
extends RefCounted
## Cuts a file of the game into pieces that stay the same from one version to the next, so an update
## only brings what changed. The package of Godot is cut where each of its own files starts; any
## other file, at every BLOCK bytes. The release and the game use this same code.

const BLOCK := 256 * 1024
const PACKAGE_MAGIC := 0x43504447
## Of the package: where its files start and where the list of them is.
const BASE_AT := 24
const LIST_AT := 32
const RELATIVE := 2


## `[start, size]` of each piece, in order and without any gap. Empty when the file does not open.
static func cut(path: String) -> Array[Vector2i]:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return []
	var ends := {file.get_length(): true}
	if file.get_length() > LIST_AT + 8 and file.get_32() == PACKAGE_MAGIC:
		_add_package(file, ends)
	else:
		for at: int in range(BLOCK, file.get_length(), BLOCK):
			ends[at] = true
	var sorted: Array = ends.keys()
	sorted.sort()
	var pieces: Array[Vector2i] = []
	var start := 0
	for end: int in sorted:
		if end > start:
			pieces.append(Vector2i(start, end - start))
			start = end
	return pieces


static func _add_package(file: FileAccess, ends: Dictionary) -> void:
	file.seek(BASE_AT - 4)
	var is_relative := file.get_32() & RELATIVE != 0
	var base := file.get_64() if is_relative else 0
	var list := file.get_64()
	if list <= 0 or list >= file.get_length():
		return
	ends[list] = true
	file.seek(list)
	for item: int in file.get_32():
		var name_size := file.get_32()
		file.seek(file.get_position() + name_size)
		var at := base + file.get_64()
		# Size, checksum and flags.
		file.seek(file.get_position() + 8 + 16 + 4)
		if file.eof_reached():
			return
		if at < file.get_length():
			ends[at] = true


static func digest(bytes: PackedByteArray) -> String:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		hashing.update(bytes)
	return hashing.finish().hex_encode()


## Digest of each piece of these files to where it is: `[path, start, size]`.
static func index(paths: Array[String]) -> Dictionary[String, Array]:
	var found: Dictionary[String, Array] = {}
	for path: String in paths:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		for piece: Vector2i in cut(path):
			file.seek(piece.x)
			found[digest(file.get_buffer(piece.y))] = [path, piece.x, piece.y]
	return found
