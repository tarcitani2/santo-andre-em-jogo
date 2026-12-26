class_name ChangelogDialog
extends RefCounted
## "Novidades": one tab for each version and, on its sheet, the word of who makes the game and what
## changed. Everything comes from Changelog.

const SIDE := Vector2(1060, 622)
const TABS_WIDE := 218.0
const KIND_WIDE := 88.0


static func open(on: Node) -> Modal:
	var modal := Modal.open(on, "Novidades", &"megaphone", SIDE)
	var line := modal.columns(20)
	var list := ScrollContainer.new()
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.custom_minimum_size.x = TABS_WIDE
	line.add_child(list)
	var tabs := VBoxContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override(&"separation", 8)
	list.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	line.add_child(scroll)
	for index: int in Changelog.ENTRIES.size():
		var version: String = Changelog.ENTRIES[index]["version"]
		var tab := SolidKey.create(("Versão " + version).to_upper(), "", _show.bind(index, scroll, tabs), SolidKey.Tone.PAPER)
		tab.custom_minimum_size.y = 48.0
		tabs.add_child(tab)
	_show(0, scroll, tabs)
	Changelog.mark_seen()
	return modal


static func _show(index: int, scroll: ScrollContainer, tabs: VBoxContainer) -> void:
	for tab: int in tabs.get_child_count():
		(tabs.get_child(tab) as SolidKey).is_on = tab == index
	for old: Node in scroll.get_children():
		if old is MarginContainer:
			scroll.remove_child(old)
			old.queue_free()
	scroll.scroll_vertical = 0
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_theme_constant_override(&"margin_right", 14)
	room.add_theme_constant_override(&"margin_bottom", 8)
	scroll.add_child(room)
	var sheet := VBoxContainer.new()
	sheet.add_theme_constant_override(&"separation", 12)
	room.add_child(sheet)
	_fill(sheet, Changelog.ENTRIES[index])


static func _fill(sheet: VBoxContainer, entry: Dictionary) -> void:
	var top := VBoxContainer.new()
	top.add_theme_constant_override(&"separation", 0)
	sheet.add_child(top)
	CardBox.words(top, entry["title"], &"Heading").add_theme_font_size_override(&"font_size", 30)
	CardBox.words(top, "Versão %s, de %s" % [entry["version"], entry["date"]], &"Small")
	if entry.has("note"):
		sheet.add_child(DevNote.create(entry["note"], Changelog.SIGNATURE))
	var card := CardBox.create(14.0)
	card.body.add_theme_constant_override(&"separation", 11)
	sheet.add_child(card)
	for change: Array in entry["changes"]:
		var kind: Array = Changelog.KINDS[change[0]]
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		card.body.add_child(row)
		var slab := Tag.create(kind[0], kind[1])
		slab.custom_minimum_size.x = KIND_WIDE
		slab.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(slab)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override(&"separation", 0)
		row.add_child(words)
		CardBox.words(words, change[1], &"Strong")
		CardBox.words(words, change[2])
