extends SceneTree
## Writes what the installed game needs to update itself: the list of the pieces of every file and one
## pack with each different piece, compressed. Used by scripts/dist.ps1:
## godot --headless --path client --script tools/build_update.gd -- <game folder> <version> <output folder>


const LEAST_PIECES := 1000


func _init() -> void:
	var arguments := OS.get_cmdline_user_args()
	var folder := arguments[0]
	var version := arguments[1]
	var pack_name := "SantoAndreEmJogo-%s.pedacos" % version
	var pack := FileAccess.open(arguments[2].path_join(pack_name), FileAccess.WRITE)
	var known: Dictionary[String, Array] = {}
	var files: Array = []
	for name: String in DirAccess.get_files_at(folder):
		var path := folder.path_join(name)
		var file := FileAccess.open(path, FileAccess.READ)
		var pieces: Array = []
		for piece: Vector2i in Pieces.cut(path):
			file.seek(piece.x)
			var bytes := file.get_buffer(piece.y)
			var digest := Pieces.digest(bytes)
			if not known.has(digest):
				var small := bytes.compress(FileAccess.COMPRESSION_ZSTD)
				known[digest] = [digest, piece.y, pack.get_position(), small.size()]
				pack.store_buffer(small)
			pieces.append(known[digest])
		files.append({"name": name, "size": file.get_length(), "sha256": FileAccess.get_sha256(path), "pieces": pieces})
	pack.close()
	var list := FileAccess.open(arguments[2].path_join(Updater.LIST), FileAccess.WRITE)
	list.store_string(JSON.stringify({"version": version, "pack": pack_name, "files": files}))
	list.close()
	print("UPDATE OK %d arquivos, %d pedacos" % [files.size(), known.size()])
	# One piece for each file of the package. Much less means that the cut stopped working.
	quit(0 if known.size() > LEAST_PIECES else 1)
