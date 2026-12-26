class_name DebtsDialog
extends RefCounted
## Everything that I owe and that is owed to me, one line each. Only I see it.

const SIDE := Vector2(820, 640)


static func open(on: Node, data: MatchData, wants: Callable) -> void:
	var modal := Modal.open(on, "Suas dívidas", &"bank", SIDE, true)
	var owes := data.loans_where(true)
	var bills := data.my_bills()
	var card := CardBox.create()
	card.head("Você deve %s" % GameClient.format_money(data.my_debt()), Palette.STRIKE, "rate_down")
	if owes.is_empty() and bills.is_empty():
		card.write("Nada. Durma tranquilo.", &"Strong")
	for bill: Dictionary in bills:
		var why := "Conta para pagar na sua vez" if bill["property"] == null else "Aluguel de %s" % data.property_short(bill["property"])
		_line(card, data, bill["creditor"], why, "", int(bill["amount"]))
	for loan: Dictionary in owes:
		var row := _line(card, data, loan["lender"], _count(loan), _pledge(data, loan), int(loan["balance"]))
		var key := SolidKey.create("Adiantar", "", modal.then(wants.bind(&"pay_ahead", int(loan["id"]))), SolidKey.Tone.PAPER)
		key.custom_minimum_size = Vector2(124, 42)
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		key.disabled = not data.may_manage()
		key.tooltip_text = "Só na sua vez, antes dos dados ou de encerrar" if key.disabled else "Pagar parcelas antes do prazo"
		row.add_child(key)
	if not owes.is_empty():
		var next: int = owes.reduce(func(sum: int, loan: Dictionary) -> int: return sum + int(loan["installment"]), 0)
		card.body.add_child(NoteBox.create("No começo de cada vez sua vence", GameClient.format_money(next), "history"))
	modal.body.add_child(card)
	var others := data.loans_where(false)
	if not others.is_empty():
		var due := CardBox.create()
		due.head("Devem a você %s" % GameClient.format_money(sum_of(others)), Palette.SIGNED, "bag")
		for loan: Dictionary in others:
			_line(due, data, loan["borrower"], _count(loan), _pledge(data, loan), int(loan["balance"]))
		modal.body.add_child(due)


static func sum_of(loans: Array) -> int:
	return loans.reduce(func(sum: int, loan: Dictionary) -> int: return sum + int(loan["balance"]), 0)


static func _count(loan: Dictionary) -> String:
	var left := int(loan["remaining"])
	return "%d parcela%s de %s" % [left, "s" if left > 1 else "", GameClient.format_money(loan["installment"])]


static func _pledge(data: MatchData, loan: Dictionary) -> String:
	return "" if loan["collateral"] == null else "Garantia: %s" % data.property_short(loan["collateral"])


## The other side, what it is about and the whole amount.
static func _line(card: CardBox, data: MatchData, who: Variant, about: String, note: String, amount: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	if who == null:
		row.add_child(IconDot.create("bank"))
	else:
		row.add_child(Portrait.create(data.character(int(who)), Vector2(42, 44)))
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override(&"separation", 0)
	CardBox.words(column, "Banco" if who == null else data.player_name(int(who)), &"Strong")
	CardBox.words(column, about if note.is_empty() else "%s. %s" % [about, note], &"Small")
	row.add_child(column)
	var total := CardBox.words(row, GameClient.format_money(amount), &"Strong")
	total.autowrap_mode = TextServer.AUTOWRAP_OFF
	total.size_flags_horizontal = Control.SIZE_SHRINK_END
	total.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.body.add_child(row)
	return row
