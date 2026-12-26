extends SceneTree
## Asks an exported package for every picture of the cast, as the game does. Used by scripts/dist.ps1:
## godot --headless --main-pack <package> --script tools/check_package.gd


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
	for line: String in missing:
		print("FALTA ", line)
	if missing.is_empty():
		print("PACOTE OK ", Cast.count(), " personagens")
	quit(mini(missing.size(), 1))


func _ask(missing: Array[String], what: String, picture: Texture2D) -> void:
	if picture == null:
		missing.append(what)
