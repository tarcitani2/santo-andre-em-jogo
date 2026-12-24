class_name Dialogs
extends RefCounted
## The smaller dialogs of the match. Each function opens one and closes it after an order.

const WORKS_NOTES: Dictionary[String, String] = {
	"residential": "Seguro. Quase não sente os eventos.",
	"commercial": "Rende bem. Sente apagão, enchente e greve.",
	"industrial": "Rende bem e desvaloriza os vizinhos.",
	"entertainment": "Rende muito. Sofre com chuva e apagão.",
}
const WORKS_ICONS: Dictionary[String, String] = {"residential": "home", "commercial": "mall", "industrial": "factory", "entertainment": "party"}
const CENTS_PER_THOUSAND := 100_000


static func works(on: Node, data: MatchData, orders: Orders, property: int) -> void:
	var modal := Modal.open(on, "Obra em %s" % data.property_short(property), 780, 520)
	modal.paper.write("Escolha o que levantar. O tipo vale até demolir.", &"Heading")
	var line := modal.columns(16)
	for option: Dictionary in data.title(property).get("build_options", []):
		var kind: String = option["kind"]
		var tile := VBoxContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_constant_override("separation", 5)
		tile.add_child(Emblem.create(WORKS_ICONS[kind], Palette.CLOCK, 92.0))
		for text: Array in [[Desk.KIND_NAMES[kind], &"Heading"], ["Nível %d de 3" % int(option["level"]), &"Small"], [WORKS_NOTES[kind], &"Label"], ["Aluguel vai a %s" % GameClient.format_money(option["rent"]), &"Strong"]]:
			var label := Label.new()
			label.text = text[0]
			label.theme_type_variation = text[1]
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tile.add_child(label)
		var key := Button.new()
		key.text = "Pagar %s" % GameClient.format_money(option["cost"])
		key.disabled = data.my_cash() < int(option["cost"])
		key.size_flags_vertical = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
		key.pressed.connect(func() -> void:
			orders.build(property, kind)
			modal.close())
		tile.add_child(key)
		line.add_child(tile)


static func permit(on: Node, data: MatchData, orders: Orders, about: Dictionary) -> void:
	var neighbor: int = about["neighbor"]
	var modal := Modal.open(on, "Pedido de licença", 520, 420)
	modal.paper.write("%s é de %s. Sem licença, nada de obra em %s." % [
		data.property_short(neighbor), data.player_name(data.owner_of(neighbor)), data.property_short(about["property"])])
	modal.paper.write("A licença é para sempre, mesmo se a rua mudar de dono.", &"Small")
	modal.paper.write("Quanto você oferece por ela", &"Strong")
	var fee := _money_box(0)
	modal.paper.put(fee)
	modal.keys([["Cancelar", modal.close], ["Pedir licença", func() -> void:
		orders.request_permit(about["property"], neighbor, int(fee.value) * CENTS_PER_THOUSAND)
		modal.close(), &"ActionButton"]])


## My hand. Only the count of it is public.
static func hand(on: Node, data: MatchData, orders: Orders) -> void:
	var must_discard := data.is_my_turn() and data.phase_kind() == "awaiting_discard"
	var modal := Modal.open(on, "Escolha uma para descartar" if must_discard else "Suas cartas", 760, 540, Palette.STRIKE if must_discard else Palette.SIGNED)
	if data.my_cards().is_empty():
		modal.paper.write("Mão vazia.", &"Title")
		modal.paper.write("Cartas aparecem em Sorte ou Revés. As que dá para guardar vêm para cá, e só você vê.")
		return
	var line := modal.columns(20)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	for index: int in data.my_cards().size():
		var card: Dictionary = data.my_cards()[index]
		var tile := VBoxContainer.new()
		tile.add_theme_constant_override("separation", 12)
		var view := CardView.create(card["code"])
		tile.add_child(view)
		view.deal.call_deferred(Vector2(260, 120), index * 0.09)
		tile.add_child(_card_key(data, orders, card, must_discard, modal))
		line.add_child(tile)


static func _card_key(data: MatchData, orders: Orders, card: Dictionary, must_discard: bool, modal: Modal) -> Control:
	var id: int = card["id"]
	var code: String = card["code"]
	var key := Button.new()
	if must_discard:
		key.text = "Descartar"
		key.pressed.connect(func() -> void:
			orders.discard(id)
			modal.close())
		return key
	var mine_now := data.is_my_turn() and data.phase_kind() in ["awaiting_roll", "awaiting_end_turn"]
	key.text = "Usar"
	if not Cards.needs_street(code):
		var jail_card := code == "habeas_corpus"
		key.disabled = code == "ta_no_papel" or not mine_now or (jail_card and not data.is_jailed(data.me))
		if code == "ta_no_papel":
			key.text = "Só como reação"
		key.pressed.connect(func() -> void:
			orders.play_card(id, null, null)
			modal.close())
		return key
	var box := VBoxContainer.new()
	var target := OptionButton.new()
	target.clip_text = true
	for property: int in data.property_count():
		var holder := data.owner_of(property)
		var fits := holder == data.me if Cards.wants_own_street(code) else holder not in [data.me, MatchData.NOBODY]
		if fits and not data.is_company(property):
			target.add_item("%s, de %s" % [data.property_short(property), data.you_or_name(holder)], property)
	key.disabled = not mine_now or target.item_count == 0
	key.pressed.connect(func() -> void:
		var property := target.get_selected_id()
		orders.play_card(id, property, null)
		modal.close())
	target.custom_minimum_size = Vector2(CardView.SIZE.x, 0)
	box.add_child(target)
	box.add_child(key)
	return box


static func inbox(on: Node, data: MatchData, orders: Orders, wants: Callable) -> void:
	var modal := Modal.open(on, "Propostas na mesa", 640, 580, Palette.TRANSIT)
	var some := false
	for item: Dictionary in data.negotiations():
		some = true
		var offer: Dictionary = item["offers"][0]
		modal.paper.row(data.property_names(item["subject"]), "%s para %s" % [data.you_or_name(offer["buyer"]), data.you_or_name(item["owner"])], true)
		modal.paper.write(", ".join(data.describe_side(offer["terms"]["gives"], offer.get("shown", {}))), &"Small")
		var mine: bool = item["stage"]["stage"] == "open"
		if mine and int(item["stage"]["awaiting"]) == data.me:
			modal.keys([["Recusar", _then(modal, orders.close_offer.bind(item))], ["Contrapor", _then(modal, wants.bind(&"counter", item))], ["Aceitar", _then(modal, orders.accept_offer.bind(item)), &"ActionButton"]])
		elif mine and int(offer["buyer"]) == data.me:
			modal.keys([["Retirar", _then(modal, orders.close_offer.bind(item))]])
		modal.paper.dash()
	for sale: Dictionary in data.sales():
		some = true
		modal.paper.row("%s vende %s" % [data.you_or_name(sale["owner"]), data.property_names(sale["terms"]["receives"]["properties"])], ", ".join(data.describe_side(sale["terms"]["gives"], sale.get("shown", {}))), true)
		if int(sale["owner"]) == data.me:
			modal.keys([["Retirar anúncio", _then(modal, orders.withdraw_sale.bind(int(sale["id"])))]])
		else:
			modal.keys([["Aceitar o anúncio", _then(modal, orders.accept_sale.bind(int(sale["id"]))), &"ActionButton"]])
		modal.paper.dash()
	for request: Dictionary in data.view.get("permit_requests", []):
		some = true
		modal.paper.row("%s quer construir em %s" % [data.you_or_name(request["from"]), data.property_short(request["property"])], GameClient.format_money(request["fee"]), true)
		if data.owner_of(request["neighbor"]) == data.me:
			modal.keys([["Negar", _then(modal, orders.answer_permit.bind(int(request["id"]), false))], ["Dar licença para sempre", _then(modal, orders.answer_permit.bind(int(request["id"]), true)), &"ActionButton"]])
		modal.paper.dash()
	for loan: Dictionary in data.view.get("loan_proposals", []):
		some = true
		modal.paper.row("%s empresta a %s" % [data.you_or_name(loan["lender"]), data.you_or_name(loan["borrower"])], GameClient.format_money(loan["principal"]), true)
		modal.paper.write("%d parcelas de %s%s" % [int(loan["installments"]), GameClient.format_money(loan["installment"]), "" if loan["collateral"] == null else ", com %s em garantia" % data.property_short(loan["collateral"])], &"Small")
		if int(loan["by"]) == data.me:
			modal.keys([["Retirar", _then(modal, orders.withdraw_loan.bind(int(loan["id"])))]])
		elif data.me in [int(loan["lender"]), int(loan["borrower"])]:
			modal.keys([["Recusar", _then(modal, orders.answer_loan.bind(int(loan["id"]), false))], ["Assinar", _then(modal, orders.answer_loan.bind(int(loan["id"]), true)), &"ActionButton"]])
		modal.paper.dash()
	if not some:
		modal.paper.write("Nada em aberto.", &"Title")
		modal.paper.write("Toque numa casa da moldura para propor negócio pela rua de alguém ou anunciar a sua.")


## The bank on the left, friends on the right. Every value comes ready from the server.
static func bank(on: Node, data: MatchData, orders: Orders, friend: Variant) -> void:
	var modal := Modal.open(on, "Banco e empréstimos", 860, 560)
	var body := modal.columns(26)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for column: VBoxContainer in [left, right]:
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.size_flags_stretch_ratio = 1.0
		column.add_theme_constant_override("separation", 7)
		body.add_child(column)
	var credit: Dictionary = data.view.get("my_credit", {"limit": 0, "rate_bps": 0, "offers": []})
	_text(left, "Banco", &"Heading")
	_text(left, "Limite de %s, juros de %s por parcela." % [GameClient.format_money(credit["limit"]), _percent(credit["rate_bps"])])
	_offers(left, data, orders, credit, modal)
	_text(left, "O que você deve e tem a receber", &"Heading")
	if data.my_loans().is_empty():
		_text(left, "Nada. Durma tranquilo.", &"Small")
	for loan: Dictionary in data.my_loans():
		var owes := int(loan["borrower"]) == data.me
		_text(left, "%s %d parcelas de %s%s" % ["Você deve a %s:" % data.name_of(loan["lender"]) if owes else "%s deve a você:" % data.player_name(loan["borrower"]), int(loan["remaining"]), GameClient.format_money(loan["installment"]), "" if loan["collateral"] == null else " (garantia: %s)" % data.property_short(loan["collateral"])], &"Small")
	_friends(right, data, orders, friend, modal)


static func _offers(column: VBoxContainer, data: MatchData, orders: Orders, credit: Dictionary, modal: Modal) -> void:
	var offers: Array = credit.get("offers", [])
	if offers.is_empty():
		_text(column, "O banco não empresta para você agora.", &"Strong")
		return
	var amounts := OptionButton.new()
	var counts := OptionButton.new()
	for offer: Dictionary in offers:
		var amount: int = offer["amount"]
		if amounts.item_count == 0 or int(amounts.get_item_metadata(amounts.item_count - 1)) != amount:
			amounts.add_item(GameClient.format_money(amount))
			amounts.set_item_metadata(amounts.item_count - 1, amount)
	for count: int in range(2, 7):
		counts.add_item("em %d parcelas" % count, count)
	var line := HBoxContainer.new()
	for choice: OptionButton in [amounts, counts]:
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(choice)
	column.add_child(line)
	var result := _text(column, "", &"Strong")
	var key := Button.new()
	key.theme_type_variation = &"ActionButton"
	key.text = "Pegar empréstimo"
	key.disabled = data.is_jailed(data.me)
	column.add_child(key)
	var show_terms := func() -> void:
		for offer: Dictionary in offers:
			if int(offer["amount"]) == int(amounts.get_selected_metadata()) and int(offer["installments"]) == counts.get_selected_id():
				result.text = "%d parcelas de %s, uma por turno seu." % [int(offer["installments"]), GameClient.format_money(offer["installment"])]
	amounts.item_selected.connect(show_terms.unbind(1))
	counts.item_selected.connect(show_terms.unbind(1))
	show_terms.call()
	key.pressed.connect(func() -> void:
		orders.borrow(int(amounts.get_selected_metadata()), counts.get_selected_id())
		modal.close())


static func _friends(column: VBoxContainer, data: MatchData, orders: Orders, friend: Variant, modal: Modal) -> void:
	_text(column, "Entre amigos", &"Heading")
	var direction := OptionButton.new()
	direction.add_item("Eu empresto para", 0)
	direction.add_item("Eu peço para", 1)
	var who := OptionButton.new()
	for player: Dictionary in data.view["players"]:
		if int(player["id"]) != data.me and not player["bankrupt"]:
			who.add_item(data.player_name(player["id"]), int(player["id"]))
	if friend is int:
		who.select(maxi(0, who.get_item_index(friend)))
	else:
		direction.select(1)
	var principal := _money_box(100)
	var count := SpinBox.new()
	count.min_value = 2
	count.max_value = 6
	count.value = 3
	var each := _money_box(40)
	var collateral := OptionButton.new()
	collateral.clip_text = true
	var list_streets := func() -> void:
		collateral.clear()
		collateral.add_item("sem garantia", 999)
		var borrower := data.me if direction.get_selected_id() == 1 else who.get_selected_id()
		for property: int in data.properties_of(borrower):
			if not data.title(property).get("mortgaged", false):
				collateral.add_item(data.property_short(property), property)
	list_streets.call()
	direction.item_selected.connect(list_streets.unbind(1))
	who.item_selected.connect(list_streets.unbind(1))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 7)
	for item: Array in [["Quem", direction], ["Amigo", who], ["Valor", principal], ["Parcelas", count], ["Cada parcela", each], ["Garantia", collateral]]:
		var label := Label.new()
		label.text = item[0]
		grid.add_child(label)
		(item[1] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(item[1] as Control)
	column.add_child(grid)
	_text(column, "Se a parcela atrasar, quem emprestou pode ficar com a rua da garantia.", &"Small")
	var key := Button.new()
	key.text = "Propor"
	key.disabled = who.item_count == 0
	key.pressed.connect(func() -> void:
		var other := who.get_selected_id()
		var asks := direction.get_selected_id() == 1
		var street: Variant = null if collateral.get_selected_id() == 999 else collateral.get_selected_id()
		orders.propose_loan(other if asks else data.me, data.me if asks else other, int(principal.value) * CENTS_PER_THOUSAND, int(count.value), int(each.value) * CENTS_PER_THOUSAND, street)
		modal.close())
	column.add_child(key)


static func person(on: Node, data: MatchData, orders: Orders, id: int, wants: Callable) -> void:
	var modal := Modal.open(on, data.player_name(id), 660, 560, data.player_color(id))
	var line := modal.columns(22)
	var portrait := Portrait.create(data.person(id), Vector2(190, 220))
	portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(portrait)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(column)
	_text(column, data.look(id).label("temper"), &"Heading")
	_text(column, Appearance.TEMPER_NOTES[data.look(id).temper()], &"Small")
	var streets := data.properties_of(id)
	_text(column, "Nenhum título ainda." if streets.is_empty() else "Títulos", &"Strong")
	for property: int in streets:
		_text(column, "%s, %s%s" % [data.property_short(property), GameClient.short_money(data.quote(property)), "" if data.level(property) == 0 else ", obra nível %d" % data.level(property)], &"Small")
	if id == data.me or data.is_bankrupt(id):
		return
	var actions: Array = []
	if not streets.is_empty():
		actions.append(["Propor negócio", _then(modal, wants.bind(&"trade", {"owner": id})), &"ActionButton"])
	actions.append(["Empréstimo", _then(modal, wants.bind(&"bank", id))])
	if data.is_jailed(id):
		actions.append(["Pagar fiança de %s" % GameClient.short_money(data.view.get("bail", 0)), _then(modal, orders.pay_bail.bind(id))])
	var away: Variant = data.member(id).get("absent_ms")
	if away != null and int(away) >= 300_000:
		actions.append(["Votar pela remoção", _then(modal, orders.vote_removal.bind(id, true)), &"GraveButton"])
	modal.keys(actions)


static func history(on: Node, lines: Array[String]) -> void:
	var modal := Modal.open(on, "O que já aconteceu", 640, 520, Palette.TRANSIT)
	if lines.is_empty():
		modal.paper.write("Nada ainda.", &"Title")
	for index: int in range(lines.size() - 1, -1, -1):
		modal.paper.write(lines[index])


static func more(on: Node, wants: Callable, hosting: bool) -> void:
	var modal := Modal.open(on, "Mais", 380, 400)
	for item: Array in [["O que já aconteceu", &"history"], ["Ajustes deste computador", &"settings"], ["Encerrar a sala" if hosting else "Sair da partida", &"leave"]]:
		modal.paper.button(item[0], _then(modal, wants.bind(item[1], null)))


static func confirm(on: Node, title: String, text: String, action_text: String, action: Callable) -> Modal:
	var modal := Modal.open(on, title, 520, 400, Palette.DEBT)
	modal.paper.write(text, &"Strong")
	modal.keys([["Voltar", modal.close], [action_text, _then(modal, action), &"GraveButton"]])
	return modal


static func settings(on: Node) -> void:
	var modal := Modal.open(on, "Ajustes deste computador", 540, 560)
	modal.paper.write("Volume dos sons", &"Strong")
	var volume := HSlider.new()
	volume.max_value = 1.0
	volume.step = 0.05
	volume.value = Preferences.volume
	volume.value_changed.connect(func(value: float) -> void:
		Preferences.volume = value
		Preferences.apply(on.get_window())
		Sounds.play(&"tick"))
	modal.paper.put(volume)
	modal.paper.write("Boca dos personagens", &"Strong")
	var language := OptionButton.new()
	for item: String in ["Educada", "Leve", "Sem filtro, com palavrão"]:
		language.add_item(item)
	language.select(Preferences.language)
	language.item_selected.connect(func(index: int) -> void: Preferences.language = index)
	modal.paper.put(language)
	modal.paper.write("Só muda o que você lê. Cada um escolhe a sua.", &"Small")
	var full := CheckBox.new()
	full.text = "Tela cheia"
	full.button_pressed = Preferences.fullscreen
	full.toggled.connect(func(pressed: bool) -> void:
		Preferences.fullscreen = pressed
		Preferences.apply(on.get_window()))
	modal.paper.put(full)
	var calm := CheckBox.new()
	calm.text = "Menos movimento de câmera e de rosto"
	calm.button_pressed = Preferences.calm
	calm.toggled.connect(func(pressed: bool) -> void: Preferences.calm = pressed)
	modal.paper.put(calm)
	modal.closed.connect(Preferences.save)
	modal.keys([["Pronto", modal.close, &"ActionButton"]])


static func _then(modal: Modal, action: Callable) -> Callable:
	return func() -> void:
		modal.close()
		action.call()


static func _text(column: VBoxContainer, text: String, style: StringName = &"Label") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = style
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)
	return label


static func _money_box(thousands: int) -> SpinBox:
	var box := SpinBox.new()
	box.max_value = 1e9
	box.step = 10
	box.custom_arrow_step = 10
	box.prefix = "R$"
	box.suffix = "mil"
	box.value = thousands
	return box


static func _percent(bps: int) -> String:
	return ("%.2f%%" % (bps / 100.0)).replace(".", ",").replace(",00", "")
