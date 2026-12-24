extends SceneTree
## Prints the licenses that Godot itself declares. Used by scripts/dist.ps1:
## godot --headless --script tools/engine_licenses.gd


func _init() -> void:
	print("Godot Engine\n\n", Engine.get_license_text())
	print("\nComponentes incluídos no Godot\n")
	for component: Dictionary in Engine.get_copyright_info():
		for part: Dictionary in component["parts"]:
			print("%s: %s (%s)" % [component["name"], "; ".join(part["copyright"]), part["license"]])
	var texts := Engine.get_license_info()
	for title: String in texts:
		print("\n---- %s ----\n%s" % [title, texts[title]])
	quit()
