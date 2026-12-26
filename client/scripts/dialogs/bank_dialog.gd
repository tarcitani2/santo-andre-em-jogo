class_name BankDialog
extends RefCounted
## The bank on the left, friends on the right. Every value comes ready from the server.

const SIDE := Vector2(1060, 624)
## The loan between friends asks for more things than the one of the bank.
const FRIENDS_SHARE := 1.35
## What a friend may ask for the favour, over the whole amount.
const INTEREST: Array[int] = [0, 5, 10, 20, 30, 50]
const NO_STREET := 999


static func open(on: Node, data: MatchData, orders: Orders, friend: Variant, wants: Callable) -> void:
	var modal := Modal.open(on, "Banco", &"bank", SIDE, true)
	var line := modal.columns()
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override(&"separation", 14)
	line.add_child(left)
	_bank(left, data, orders, wants, modal)
	_sale(left, data, wants, modal)
	_debts(left, data, wants, modal)
	_friends(line, data, orders, friend, modal)


static func _bank(on: Control, data: MatchData, orders: Orders, wants: Callable, modal: Modal) -> void:
	var credit: Dictionary = data.view.get("my_credit", {"limit": 0, "rate_bps": 0, "offers": []})
	var offers: Array = credit.get("offers", [])
	var card := CardBox.create()
	on.add_child(card)
	card.head("Pegar com o banco", Palette.CLOCK, "bank")
	var line_up := HBoxContainer.new()
	line_up.add_theme_constant_override(&"separation", 10)
	CardBox.words(line_up, "Nome na praça: %s (%d)" % [CreditDialog.title(credit), int(credit.get("name", 0))], &"Strong")
	var why := SolidKey.create("Entenda", "", modal.then(wants.bind(&"credit", null)), SolidKey.Tone.PAPER)
	why.custom_minimum_size = Vector2(124, 40)
	why.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line_up.add_child(why)
	card.body.add_child(line_up)
	if offers.is_empty():
		card.write(CreditDialog.refusal(credit), &"Strong")
		return
	card.write("Até %s. Juros de %s para cada parcela." % [GameClient.format_money(credit["limit"]), _percent(credit["rate_bps"])], &"Small")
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
				var plate := _bill(int(offer["installments"]), int(offer["installment"]))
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


## The way out for who has streets and no money.
static func _sale(on: Control, data: MatchData, wants: Callable, modal: Modal) -> void:
	var has_any := data.properties_of(data.me).any(func(property: int) -> bool: return data.bank_price(property) != MatchData.NO_PRICE)
	var key := SolidKey.create("Vender ruas ao banco", "rate_down", modal.then(wants.bind(&"bank_sale", null)), SolidKey.Tone.PAPER)
	key.disabled = not has_any or not data.is_my_turn() or data.is_jailed(data.me)
	key.tooltip_text = "Só na sua vez, e fora da prisão" if key.disabled else "O banco paga metade"
	key.custom_minimum_size.y = 46.0
	on.add_child(key)


static func _debts(on: Control, data: MatchData, wants: Callable, modal: Modal) -> void:
	var card := CardBox.create()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	on.add_child(card)
	card.head("Deve e tem a receber", Palette.TRANSIT, "doc")
	var due := DebtsDialog.sum_of(data.loans_where(false))
	if data.my_debt() == 0 and due == 0:
		card.write("Nada. Durma tranquilo.")
		return
	card.body.add_child(FactRow.create("Você deve", GameClient.format_money(data.my_debt())))
	card.body.add_child(FactRow.create("Devem a você", GameClient.format_money(due)))
	var key := SolidKey.create("Ver uma por uma", "doc", modal.then(wants.bind(&"debts", null)), SolidKey.Tone.PAPER)
	key.custom_minimum_size.y = 46.0
	card.body.add_child(key)


static func _friends(on: Control, data: MatchData, orders: Orders, friend: Variant, modal: Modal) -> void:
	var card := CardBox.create()
	on.add_child(card)
	card.size_flags_stretch_ratio = FRIENDS_SHARE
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
	var principal := MoneyField.create(100 * MoneyField.THOUSAND)
	var count := Modal.choice(range(2, data.longest_term() + 1).map(func(number: int) -> Array: return ["%d parcelas" % number, number]))
	count.select(count.get_item_index(data.longest_term() / 2))
	var interest := Modal.choice(INTEREST.map(func(share: int) -> Array: return ["sem juros" if share == 0 else "%d%% no total" % share, share]))
	interest.select(INTEREST.find(10))
	# Nobody does sums: the installment comes from the other three choices.
	var installment := func() -> int:
		var total := principal.cents * (100 + interest.get_selected_id()) / 100
		# Whole reais, so nobody reads cents.
		return ceili(float(total) / count.get_selected_id() / 100.0) * 100
	var bill := CenterContainer.new()
	var show_bill := func() -> void:
		for child: Node in bill.get_children():
			child.queue_free()
		var plate := _bill(count.get_selected_id(), installment.call())
		plate.custom_minimum_size.x = 420.0
		bill.add_child(plate)
	for choice: OptionButton in [count, interest]:
		choice.item_selected.connect(show_bill.unbind(1))
	principal.changed.connect(show_bill)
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
	for item: Array in [["Valor", principal], ["Em quantas", count], ["Juros", interest], ["Garantia", collateral]]:
		var label := CardBox.words(grid, item[0], &"Strong")
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.size_flags_horizontal = Control.SIZE_FILL
		grid.add_child(item[1] as Control)
	card.body.add_child(grid)
	card.body.add_child(bill)
	show_bill.call()
	card.write("Se atrasar, quem emprestou pode ficar com a garantia.", &"Small")
	var key := SolidKey.create("Propor", "doc", func() -> void:
		var other := who.get_selected_id()
		var asks := direction.get_selected_id() == 1
		var street: Variant = null if collateral.get_selected_id() == NO_STREET else collateral.get_selected_id()
		var terms: Array = [other if asks else data.me, data.me if asks else other, principal.cents, count.get_selected_id(), installment.call(), street]
		modal.close()
		orders.propose_loan.callv(terms))
	key.custom_minimum_size.y = 54.0
	card.body.add_child(key)
	# Only what I would lend is known to me. What a friend has in the pocket is a secret.
	var check := func() -> void:
		principal.limit = data.my_cash() if direction.get_selected_id() == 0 else MoneyField.NO_LIMIT
		key.disabled = principal.is_over() or principal.cents == 0
		key.tooltip_text = "Você não tem esse dinheiro para emprestar." if principal.is_over() else ""
	principal.changed.connect(check)
	direction.item_selected.connect(check.unbind(1))
	check.call()


## What has to be paid at each turn, and what it all adds up to.
static func _bill(count: int, installment: int) -> NoteBox:
	return NoteBox.create("Devolve %s no total" % GameClient.format_money(installment * count), "%d parcelas de %s" % [count, GameClient.format_money(installment)], "sync")


static func _percent(bps: int) -> String:
	return ("%.2f%%" % (bps / 100.0)).replace(".", ",").replace(",00", "")
