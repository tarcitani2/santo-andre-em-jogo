class_name Dialogs
extends RefCounted
## The small windows of the match. The large ones have a file of their own in this folder.


static func permit(on: Node, data: MatchData, orders: Orders, about: Dictionary) -> void:
	var neighbor: int = about["neighbor"]
	var modal := Modal.open(on, "Licença", &"doc", Vector2(640, 560), true)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 14)
	line.add_child(Portrait.create(data.character(data.owner_of(neighbor)), Vector2(76, 82)))
	CardBox.words(line, "%s é de %s. Sem licença, nada de obra em %s." % [
		data.property_short(neighbor), data.player_name(data.owner_of(neighbor)), data.property_short(about["property"])], &"Strong")
	modal.body.add_child(line)
	var card := CardBox.create()
	card.write("Quanto você oferece por ela", &"Strong")
	var fee := MoneyField.create(0)
	card.body.add_child(fee)
	card.write("A licença é para sempre, mesmo se a rua mudar de dono.", &"Small")
	modal.body.add_child(card)
	modal.keys([["Cancelar", "back", modal.close], ["Pedir licença", "doc", func() -> void:
		var sum := fee.cents()
		modal.close()
		orders.request_permit(about["property"], neighbor, sum), SolidKey.Tone.GOLD]])


## The latest news first.
static func history(on: Node, lines: Array[String]) -> void:
	var modal := Modal.open(on, "O que houve", &"history", Vector2(780, 600), true)
	if lines.is_empty():
		CardBox.words(modal.body, "Nada ainda.", &"Title")
		return
	var card := CardBox.create()
	for index: int in range(lines.size() - 1, -1, -1):
		var line := HBoxContainer.new()
		line.add_theme_constant_override(&"separation", 10)
		line.add_child(Tag.create(str(index + 1), Palette.CLOCK if index == lines.size() - 1 else NoteBox.GROUND))
		CardBox.words(line, lines[index], &"Strong" if index == lines.size() - 1 else &"Label")
		card.body.add_child(line)
	modal.body.add_child(card)


static func more(on: Node, wants: Callable, hosting: bool) -> void:
	var modal := Modal.open(on, "Mais", &"menu", Vector2(540, 520), true)
	for item: Array in [["O que já aconteceu", "history", &"history"], ["Ajustes", "gear", &"settings"], ["Encerrar a sala" if hosting else "Sair da partida", "exit", &"leave"]]:
		var key := SolidKey.create(item[0], item[1], modal.then(wants.bind(item[2], null)), SolidKey.Tone.PAPER)
		key.custom_minimum_size.y = 62.0
		modal.body.add_child(key)


## Something without a way back. The red key does it.
static func confirm(on: Node, title: String, text: String, action_text: String, action: Callable) -> Modal:
	var modal := Modal.open(on, title, &"strike", Vector2(680, 460), true)
	CardBox.words(modal.body, text, &"Strong").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal.keys([["Voltar", "back", modal.close], [action_text, "exit", modal.then(action), SolidKey.Tone.RED]])
	return modal
