class_name PersonDialog
extends RefCounted
## Somebody at the table: who they are and what they own, which is public. Never their money.

const SIDE := Vector2(840, 600)
const LONG_ABSENCE_MS := 300_000


static func open(on: Node, data: MatchData, orders: Orders, id: int, wants: Callable) -> void:
	var character := data.character(id)
	var modal := Modal.open(on, data.player_name(id), &"person", SIDE, true)
	var line := modal.columns(22)
	var portrait := Portrait.create(character, Vector2(230, 280))
	portrait.slant = 14.0
	portrait.border = 4.0
	portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(portrait)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 8)
	line.add_child(column)
	CardBox.words(column, Cast.title(character), &"Title")
	CardBox.words(column, "%s. %s" % [Cast.tag(character), Cast.note(character)], &"Small")
	_titles(column, data, id)
	_keys(modal, data, orders, id, wants)


static func ask_to_kick(on: Node, data: MatchData, orders: Orders, id: int) -> void:
	Dialogs.confirm(on, "Expulsar %s?" % data.player_name(id), "Sai da partida na hora e não volta para este lugar. O dinheiro e as ruas vão para o banco, e as dívidas acabam.", "Expulsar", orders.kick.bind(id))


static func _titles(column: VBoxContainer, data: MatchData, id: int) -> void:
	var streets := data.properties_of(id)
	var card := CardBox.create()
	column.add_child(card)
	card.head("Títulos" if not streets.is_empty() else "Nenhum título ainda", data.player_color(id), "home")
	for property: int in streets:
		var line := HBoxContainer.new()
		line.add_theme_constant_override(&"separation", 9)
		var band := ColorRect.new()
		band.color = data.property_color(property)
		band.custom_minimum_size = Vector2(9, 24)
		line.add_child(band)
		var label := CardBox.words(line, data.property_short(property))
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_text = true
		if data.level(property) > 0:
			line.add_child(LevelDots.create(data.level(property), WorksDialog.MOST))
		var worth := CardBox.words(line, GameClient.short_money(data.quote(property)), &"Strong")
		worth.autowrap_mode = TextServer.AUTOWRAP_OFF
		worth.size_flags_horizontal = Control.SIZE_SHRINK_END
		card.body.add_child(line)


static func _keys(modal: Modal, data: MatchData, orders: Orders, id: int, wants: Callable) -> void:
	if id == data.me or data.is_bankrupt(id):
		return
	var keys: Array = [["Empréstimo", "bank", modal.then(wants.bind(&"bank", id))]]
	if data.is_jailed(id):
		keys.append(["Pagar fiança: %s" % GameClient.short_money(data.view.get("bail", 0)), "key", modal.then(orders.pay_bail.bind(id))])
	if not data.properties_of(id).is_empty():
		keys.append(["Propor negócio", "trade", modal.then(wants.bind(&"trade", {"owner": id})), SolidKey.Tone.GOLD])
	modal.keys(keys)
	if data.is_host():
		# The question goes over the same place where this window was.
		var on := modal.get_parent()
		modal.keys([["Expulsar da partida", "exit", modal.then(ask_to_kick.bind(on, data, orders, id)), SolidKey.Tone.RED]])
		return
	var away: Variant = data.member(id).get("absent_ms")
	if away != null and int(away) >= LONG_ABSENCE_MS:
		modal.keys([["Votar pela remoção", "exit", modal.then(orders.vote_removal.bind(id, true)), SolidKey.Tone.RED]])
