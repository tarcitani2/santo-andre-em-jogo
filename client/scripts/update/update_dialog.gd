class_name UpdateDialog
extends RefCounted
## Offers the new version over the menu and shows how much of it has arrived.

const SIDE := Vector2(660, 460)


static func open(on: Node, updater: Updater, version: String, bytes: int) -> void:
	var modal := Modal.open(on, "Versão nova", &"gift", SIDE, true)
	var note := CardBox.words(modal.body, "Saiu a versão %s. O jogo baixa só o que mudou, %s, e abre de novo sozinho." % [version, _size(bytes)], &"Strong")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var small := CardBox.words(modal.body, "Todos na mesma sala precisam da mesma versão.", &"Small")
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bar := Gauge.new()
	bar.step = 0.0
	bar.editable = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.focus_mode = Control.FOCUS_NONE
	bar.hide()
	modal.body.add_child(bar)
	var keys := modal.keys([["Agora não", "back", modal.close], ["Atualizar", "enter", func() -> void: pass, SolidKey.Tone.GOLD]])
	var show_share := func(share: float) -> void:
		bar.value = share
		note.text = "Baixando: %d%%" % roundi(share * 100.0) if share < 1.0 else "Conferindo os arquivos…"
	keys[1].pressed.connect(func() -> void:
		keys[1].disabled = true
		bar.show()
		show_share.call(0.0)
		updater.install())
	var tell := func(why: String) -> void:
		note.text = why
		bar.hide()
		keys[1].disabled = false
	updater.advanced.connect(show_share)
	updater.failed.connect(tell)
	modal.tree_exiting.connect(func() -> void:
		updater.advanced.disconnect(show_share)
		updater.failed.disconnect(tell))


## Looks for a new version because somebody asked, and always says what came of it.
static func ask(on: Node, updater: Updater) -> void:
	var modal := Modal.open(on, "Atualizar", &"gear", SIDE, true)
	var note := CardBox.words(modal.body, "Procurando versão nova…", &"Strong")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var small := CardBox.words(modal.body, "Seu jogo está na versão %s." % GameClient.core_version(), &"Small")
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal.keys([["Fechar", "back", modal.close], ["Baixar pelo site", "enter", OS.shell_open.bind(Updater.PAGE)]])
	if updater == null:
		note.text = "Só o jogo instalado se atualiza sozinho. Baixe o instalador pelo site."
		return
	var tell := func(why: String) -> void: note.text = why
	# The window of the new version takes this place.
	var leave := func(_version: String, _bytes: int) -> void: modal.close()
	updater.nothing_new.connect(tell)
	updater.found.connect(leave)
	modal.tree_exiting.connect(func() -> void:
		updater.nothing_new.disconnect(tell)
		updater.found.disconnect(leave))
	updater.ask()


static func _size(bytes: int) -> String:
	return "menos de 1 MB" if bytes < 1_000_000 else "%d MB" % ceili(bytes / 1_000_000.0)
