class_name BankDialog
extends RefCounted
## The bank on the left, friends on the right. Every value comes ready from the server.

const SIDE := Vector2(1060, 624)
const NO_STREET := 999


static func open(on: Node, data: MatchData, orders: Orders, friend: Variant) -> void:
	var modal := Modal.open(on, "Banco", &"bank", SIDE, true)
	var line := modal.columns()
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override(&"separation", 14)
	line.add_child(left)
	_bank(left, data, orders, modal)
	_debts(left, data)
	_friends(line, data, orders, friend, modal)


static func _bank(on: Control, data: MatchData, orders: Orders, modal: Modal) -> void:
	var credit: Dictionary = data.view.get("my_credit", {"limit": 0, "rate_bps": 0, "offers": []})
	var offers: Array = credit.get("offers", [])
	var card := CardBox.create()
	on.add_child(card)
	card.head("Pegar com o banco", Palette.CLOCK, "bank")
	if offers.is_empty():
		card.write("O banco não empresta para você agora.", &"Strong")
		return
	card.write("Limite de %s, juros de %s por parcela." % [GameClient.format_money(credit["limit"]), _percent(credit["rate_bps"])], &"Small")
	var sums: Array = []
	for offer: Dictionary in offers:
		if sums.is_empty() or sums[-1] != int(offer["amount"]):
			sums.append(int(offer["amount"]))
	var note := CenterContainer.new()
	var amounts := Modal.choice(sums.map(func(sum: int) -> Array: return [GameClient.format_money(sum), sums.find(sum)]))
	var counts := Modal.choice(range(2, data.longest_term() + 1).map(func(count: int) -> Array: return ["em %d parcelas" % count, count]))
	counts.select(counts.item_count - 1)
	var show_terms := func() -> void:
		for child: Node in note.get_children():
			child.queue_free()
		for offer: Dictionary in offers:
			if int(offer["amount"]) == sums[amounts.get_selected_id()] and int(offer["installments"]) == counts.get_selected_id():
				var plate := NoteBox.create("Uma por turno seu", "%d parcelas de %s" % [int(offer["installments"]), GameClient.format_money(offer["installment"])], "sync")
				plate.custom_minimum_size.x = 420.0
				note.add_child(plate)
	for choice: OptionButton in [amounts, counts]:
		choice.item_selected.connect(show_terms.unbind(1))
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 10)
	line.add_child(amounts)
	line.add_child(counts)
	card.body.add_child(line)
	card.body.add_child(note)
	show_terms.call()
	var key := SolidKey.create("Pegar empréstimo", "bank", func() -> void:
		var sum: int = sums[amounts.get_selected_id()]
		var count := counts.get_selected_id()
		modal.close()
		orders.borrow(sum, count))
	key.custom_minimum_size.y = 54.0
	key.disabled = data.is_jailed(data.me)
	card.body.add_child(key)


static func _debts(on: Control, data: MatchData) -> void:
	var card := CardBox.create()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	on.add_child(card)
	card.head("Deve e tem a receber", Palette.TRANSIT, "doc")
	if data.my_loans().is_empty():
		card.write("Nada. Durma tranquilo.")
	for loan: Dictionary in data.my_loans():
		var owes := int(loan["borrower"]) == data.me
		var line := HBoxContainer.new()
		line.add_theme_constant_override(&"separation", 10)
		line.add_child(Tag.create("Deve" if owes else "Recebe", Palette.DEBT if owes else Palette.SIGNED))
		var who: String = ("ao banco" if loan["lender"] == null else "a %s" % data.name_of(loan["lender"])) if owes else "de %s" % data.player_name(loan["borrower"])
		var text := "%s: %d × %s" % [who, int(loan["remaining"]), GameClient.format_money(loan["installment"])]
		if loan["collateral"] != null:
			text += "\nGarantia: %s" % data.property_short(loan["collateral"])
		CardBox.words(line, text, &"Small")
		card.body.add_child(line)


static func _friends(on: Control, data: MatchData, orders: Orders, friend: Variant, modal: Modal) -> void:
	var card := CardBox.create()
	on.add_child(card)
	card.head("Entre amigos", Palette.SIGNED, "people")
	var others: Array = []
	for player: Dictionary in data.view["players"]:
		if int(player["id"]) != data.me and not player["bankrupt"]:
			others.append([data.player_name(player["id"]), int(player["id"])])
	if others.is_empty():
		card.write("Não sobrou ninguém para emprestar.", &"Strong")
		return
	var direction := Modal.choice([["Eu empresto para", 0], ["Eu peço para", 1]])
	var who := Modal.choice(others)
	if friend is int:
		who.select(maxi(0, who.get_item_index(friend)))
	else:
		direction.select(1)
	var principal := MoneyField.create(100)
	var each := MoneyField.create(40, [10, 50])
	var count := Modal.choice(range(2, data.longest_term() + 1).map(func(number: int) -> Array: return ["%d parcelas" % number, number]))
	count.select(1)
	var collateral := Modal.choice([])
	var list_streets := func() -> void:
		collateral.clear()
		collateral.add_item("sem garantia", NO_STREET)
		var borrower := data.me if direction.get_selected_id() == 1 else who.get_selected_id()
		for property: int in data.properties_of(borrower):
			if not data.title(property).get("mortgaged", false):
				collateral.add_item(data.property_short(property), property)
	list_streets.call()
	var face := Portrait.create(data.character(who.get_selected_id()), Vector2(76, 82))
	who.item_selected.connect(func(_index: int) -> void: face.character = data.character(who.get_selected_id()))
	for choice: OptionButton in [direction, who]:
		choice.item_selected.connect(list_streets.unbind(1))
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 12)
	line.add_child(face)
	var people := VBoxContainer.new()
	people.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	people.add_child(direction)
	people.add_child(who)
	line.add_child(people)
	card.body.add_child(line)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 12)
	grid.add_theme_constant_override(&"v_separation", 9)
	for item: Array in [["Valor", principal], ["Em quantas", count], ["Cada uma", each], ["Garantia", collateral]]:
		var label := CardBox.words(grid, item[0], &"Strong")
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.size_flags_horizontal = Control.SIZE_FILL
		grid.add_child(item[1] as Control)
	card.body.add_child(grid)
	card.write("Se a parcela atrasar, quem emprestou pode ficar com a rua da garantia.", &"Small")
	var key := SolidKey.create("Propor", "doc", func() -> void:
		var other := who.get_selected_id()
		var asks := direction.get_selected_id() == 1
		var street: Variant = null if collateral.get_selected_id() == NO_STREET else collateral.get_selected_id()
		var terms: Array = [other if asks else data.me, data.me if asks else other, principal.cents(), count.get_selected_id(), each.cents(), street]
		modal.close()
		orders.propose_loan.callv(terms))
	key.custom_minimum_size.y = 54.0
	card.body.add_child(key)


static func _percent(bps: int) -> String:
	return ("%.2f%%" % (bps / 100.0)).replace(".", ",").replace(",00", "")
