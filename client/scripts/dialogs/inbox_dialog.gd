class_name InboxDialog
extends RefCounted
## Everything that is open on the table: offers, sales, permits and loans. One card for each,
## with the keys of whoever may answer.

const SIDE := Vector2(900, 624)


static func open(on: Node, data: MatchData, orders: Orders, wants: Callable) -> void:
	var modal := Modal.open(on, "Propostas", &"doc", SIDE, true)
	for item: Dictionary in data.negotiations():
		_offer(modal, data, orders, wants, item)
	for sale: Dictionary in data.sales():
		_sale(modal, data, orders, sale)
	for request: Dictionary in data.view.get("permit_requests", []):
		_permit(modal, data, orders, request)
	for loan: Dictionary in data.view.get("loan_proposals", []):
		_loan(modal, data, orders, loan)
	if modal.body.get_child_count() == 0:
		CardBox.words(modal.body, "Nada em aberto.", &"Title")
		CardBox.words(modal.body, "Toque numa casa do tabuleiro para propor negócio pela rua de alguém ou anunciar a sua.")


static func _offer(modal: Modal, data: MatchData, orders: Orders, wants: Callable, item: Dictionary) -> void:
	var offer: Dictionary = item["offers"][0]
	var stage: String = item["stage"]["stage"]
	var keys: Array = []
	if stage == "open" and int(item["stage"]["awaiting"]) == data.me:
		keys = [
			["Recusar", "back", modal.then(orders.close_offer.bind(item))], ["Contrapor", "trade", modal.then(wants.bind(&"counter", item))],
			["Aceitar", "check", modal.then(orders.accept_offer.bind(item)), SolidKey.Tone.GOLD]]
	elif stage == "open" and int(offer["buyer"]) == data.me:
		keys = [] if item.get("firm", false) else [["Retirar", "undo", modal.then(orders.close_offer.bind(item))]]
	var note := "%s para %s" % [data.you_or_name(offer["buyer"]), data.you_or_name(item["owner"])]
	if stage == "open" and keys.is_empty() and data.me in [int(offer["buyer"]), int(item["owner"])]:
		note += ". Fica de pé por uma rodada inteira."
	_card(modal, "Oferta" if stage == "open" else "Em disputa", Palette.TRANSIT if stage == "open" else Palette.STRIKE, data.character(offer["buyer"]),
		data.property_names(item["subject"]), note,
		data.describe_side(offer["terms"]["gives"], offer.get("shown", {})), keys)


static func _sale(modal: Modal, data: MatchData, orders: Orders, sale: Dictionary) -> void:
	var id := int(sale["id"])
	var keys: Array = [["Aceitar o anúncio", "check", modal.then(orders.accept_sale.bind(id)), SolidKey.Tone.GOLD]]
	if int(sale["owner"]) == data.me:
		keys = [["Retirar anúncio", "undo", modal.then(orders.withdraw_sale.bind(id))]]
	_card(modal, "Anúncio", Palette.CLOCK, data.character(sale["owner"]),
		data.property_names(sale["terms"]["receives"]["properties"]), "%s vende" % data.you_or_name(sale["owner"]),
		data.describe_side(sale["terms"]["gives"], sale.get("shown", {})), keys)


static func _permit(modal: Modal, data: MatchData, orders: Orders, request: Dictionary) -> void:
	var id := int(request["id"])
	var keys: Array = []
	if data.owner_of(request["neighbor"]) == data.me:
		keys = [
			["Negar", "back", modal.then(orders.answer_permit.bind(id, false))],
			["Dar licença", "check", modal.then(orders.answer_permit.bind(id, true)), SolidKey.Tone.GOLD]]
	var worth: Array = data.describe_side({"cash": request["fee"], "passes": [] if request.get("pass") == null else [request["pass"]]})
	if worth.is_empty():
		worth = ["de graça"]
	_card(modal, "Licença", Palette.SIGNED, data.character(request["from"]),
		data.property_short(request["property"]), "%s quer construir aqui" % data.you_or_name(request["from"]), worth, keys)


static func _loan(modal: Modal, data: MatchData, orders: Orders, loan: Dictionary) -> void:
	var id := int(loan["id"])
	var keys: Array = []
	if int(loan["by"]) == data.me:
		keys = [["Retirar", "undo", modal.then(orders.withdraw_loan.bind(id))]]
	elif data.me in [int(loan["lender"]), int(loan["borrower"])]:
		keys = [
			["Recusar", "back", modal.then(orders.answer_loan.bind(id, false))],
			["Assinar", "check", modal.then(orders.answer_loan.bind(id, true)), SolidKey.Tone.GOLD]]
	var note := "%d parcelas de %s, %s no total" % [int(loan["installments"]), GameClient.format_money(loan["installment"]), GameClient.format_money(int(loan["installments"]) * int(loan["installment"]))]
	if loan["collateral"] != null:
		note += ", com %s em garantia" % data.property_short(loan["collateral"])
	_card(modal, "Empréstimo", Color("c79bff"), data.character(loan["lender"]),
		"%s empresta a %s" % [data.you_or_name(loan["lender"]), data.you_or_name(loan["borrower"])], note, [GameClient.format_money(loan["principal"])], keys)


## The face of whoever proposes, what it is about, what is on offer and the keys under it.
static func _card(modal: Modal, kind: String, color: Color, character: int, title: String, note: String, worth: Array, keys: Array) -> void:
	var card := CardBox.create(9.0)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 14)
	line.add_child(Portrait.create(character, Vector2(54, 58)))
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = 1.5
	column.add_theme_constant_override(&"separation", 1)
	column.add_child(Tag.create(kind, color))
	CardBox.words(column, title, &"Heading")
	CardBox.words(column, note, &"Small")
	line.add_child(column)
	var price := VBoxContainer.new()
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price.add_theme_constant_override(&"separation", 0)
	for index: int in worth.size():
		var is_money := index == 0 and String(worth[index]).begins_with("R$")
		var label := CardBox.words(price, worth[index] if index == 0 else "+ " + String(worth[index]), &"Money" if is_money else &"Strong")
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(price)
	card.body.add_child(line)
	if not keys.is_empty():
		card.body.add_child(Modal.key_row(keys, 46.0))
	modal.body.add_child(card)
