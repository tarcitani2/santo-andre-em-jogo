class_name TargetDialog
extends RefCounted
## On whom a card is played: the card on the left, everybody it may reach on the right, and the
## exact move in words before it is made.

const SIDE := Vector2(920, 600)


static func open(on: Node, data: MatchData, orders: Orders, card: Dictionary) -> void:
	var code: String = card["code"]
	var modal := Modal.open(on, "Em quem?", StringName(Cards.face(code).icon), SIDE)
	var line := modal.columns(24)
	var left := VBoxContainer.new()
	left.add_child(CardView.create(code))
	line.add_child(left)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation", 10)
	line.add_child(list)
	var chosen: Array[int] = [MatchData.NOBODY]
	var sentence := modal.sentence()
	sentence.text = "Escolha uma rua." if Cards.needs_street(code) else ("Escolha quem sai da prisão." if code == "habeas_corpus" else "Escolha um amigo.")
	var keys := modal.keys([
		["Voltar", "back", modal.close],
		["Jogar a carta", "check", func() -> void:
			modal.close()
			if Cards.needs_street(code):
				orders.play_card(int(card["id"]), chosen[0], null)
			else:
				orders.play_card(int(card["id"]), null, chosen[0]), SolidKey.Tone.GOLD]])
	keys[1].disabled = true
	var group := ButtonGroup.new()
	var add := func(sheet: CardBox, word: String, value: String, color: Color, target: int, says: String) -> void:
		var row := TickRow.create(word, value, color)
		row.button_group = group
		row.pressed.connect(func() -> void:
			chosen[0] = target
			sentence.text = says
			keys[1].disabled = false)
		sheet.body.add_child(row)
	if Cards.wants_free_street(code):
		var free_sheet := CardBox.create(9.0)
		free_sheet.head("Ruas livres", Palette.SIGNED, "")
		list.add_child(free_sheet)
		for property: int in range(data.property_count()):
			if not Cards.fits(code, property, data):
				continue
			var value := "cotação %s" % GameClient.short_money(data.title(property)["quote"])
			var says := "Você vai direto para %s para poder comprar." % data.property_short(property)
			add.call(free_sheet, data.property_short(property), value, data.property_color(property), property, says)
		return
	for player: Dictionary in data.view["players"]:
		var id := int(player["id"])
		var whose := "sua" if id == data.me else "de %s" % data.player_name(id)
		if not Cards.needs_street(code):
			if not Cards.fits_player(code, id, data):
				continue
			if code == "habeas_corpus":
				add.call(_sheet(list, data, id), data.you_or_name(id), "na prisão", data.player_color(id), id, "%s sai da prisão agora, sem pagar fiança." % data.you_or_name(id))
			else:
				var cards_count := int(player.get("cards", 0))
				var info := "%d %s" % [cards_count, "carta" if cards_count == 1 else "cartas"] if code == "mao_boba" else GoalsText.titles(data.properties_of(id).size())
				var says := "%s em %s. A mesa tem 10 segundos para defender." % [Cards.title(code), data.player_name(id)]
				add.call(_sheet(list, data, id), data.player_name(id), info, data.player_color(id), id, says)
			continue
		var streets := data.properties_of(id).filter(func(property: int) -> bool: return Cards.fits(code, property, data))
		if streets.is_empty():
			continue
		var sheet := _sheet(list, data, id)
		for property: int in streets:
			var level := data.level(property)
			var value := "aluguel %s" % GameClient.short_money(data.title(property)["rent"])
			if level > 0:
				value = "obra nível %d, %s" % [level, value]
			var says := "%s em %s, %s." % [Cards.title(code), data.property_short(property), whose]
			if not Cards.wants_own_street(code):
				says += " A mesa tem 10 segundos para defender."
			add.call(sheet, data.property_short(property), value, data.property_color(property), property, says)


static func _sheet(on: Control, data: MatchData, player: int) -> CardBox:
	var sheet := CardBox.create(9.0)
	sheet.head(data.you_or_name(player), data.player_color(player), "", data.character(player))
	on.add_child(sheet)
	return sheet
