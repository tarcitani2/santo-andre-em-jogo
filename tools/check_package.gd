extends SceneTree
## Asks an exported package for every picture of the cast and of the holidays and for their songs, as the game does. Used by scripts/dist.ps1:
## godot --headless --main-pack <package> --script tools/check_package.gd
##
## It runs without the extension, so nothing here may reach a script that names GameClient.


func _init() -> void:
	var missing: Array[String] = []
	for who: int in Cast.count():
		for pose: StringName in Cast.REACTIONS + ([&"joy"] as Array[StringName]):
			for large: bool in [true, false]:
				_ask(missing, "%s de %s" % [pose, Cast.title(who)], Cast.face(who, pose, large))
		_ask(missing, "corpo de %s" % Cast.title(who), Cast.body(who, true))
		_ask(missing, "peça de %s" % Cast.title(who), Cast.body(who))
		_ask(missing, "palco de %s" % Cast.title(who), Cast.hero(who))
		_ask(missing, "cenário de %s" % Cast.title(who), Cast.scenery(who))
		if Cast.is_secret(who):
			_ask(missing, "chave de %s" % Cast.title(who), Cast.key_picture(who))
	var parties := DirAccess.get_directories_at(Season.ART.get_base_dir().get_base_dir())
	if parties.size() != Music.HOLIDAY_SHAPES.size():
		missing.append("feriados: ha enfeites de %d e musica de %d" % [parties.size(), Music.HOLIDAY_SHAPES.size()])
	for party: String in parties:
		Season.forced = party
		for piece: String in ["canto", "a", "b", Logo.DRESS, SeasonTrim.PIECE]:
			_ask(missing, "%s de %s" % [piece, party], Season.piece(piece))
	for song: String in Music.HOLIDAY_SHAPES:
		if not ResourceLoader.exists(Music.HOLIDAYS % song):
			missing.append("música de %s" % song)
	for line: String in missing:
		print("FALTA ", line)
	if missing.is_empty():
		print("PACOTE OK ", Cast.count(), " personagens")
	quit(mini(missing.size(), 1))


func _ask(missing: Array[String], what: String, picture: Texture2D) -> void:
	if picture == null:
		missing.append(what)
