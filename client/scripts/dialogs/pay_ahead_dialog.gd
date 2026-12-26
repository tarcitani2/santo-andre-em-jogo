class_name PayAheadDialog
extends RefCounted
## Pays the next installments of a loan of mine before they are due, one or all of them.

const SIDE := Vector2(640, 520)


static func open(on: Node, data: MatchData, orders: Orders, about: Variant) -> void:
	var loan := _loan(data, about)
	var modal := Modal.open(on, "Adiantar parcelas", &"bank", SIDE, true)
	if loan.is_empty():
		CardBox.words(modal.body, "Essa dívida já acabou.", &"Title")
		return
	var left := int(loan["remaining"])
	var each := int(loan["installment"])
	var balance := int(loan["balance"])
	CardBox.words(modal.body, "Você deve %s %s." % [GameClient.format_money(balance), "ao banco" if loan["lender"] == null else "a %s" % data.name_of(loan["lender"])], &"Strong")
	var card := CardBox.create()
	card.write("Quantas parcelas pagar agora", &"Strong")
	var count := Modal.choice(range(1, left + 1).map(func(number: int) -> Array:
		return ["tudo, %d parcela%s" % [left, "s" if left > 1 else ""] if number == left else "%d parcela%s" % [number, "s" if number > 1 else ""], number]))
	card.body.add_child(count)
	card.write("O valor é o combinado: pagar antes não dá desconto nos juros, mas livra as próximas vezes%s." % (
		" e solta %s da garantia" % data.property_short(loan["collateral"]) if loan["collateral"] != null else ""), &"Small")
	modal.body.add_child(card)
	var sum := modal.sentence()
	# The last installment may be smaller, so nothing goes beyond what is owed.
	var amount := func() -> int: return mini(each * count.get_selected_id(), balance)
	var pay := modal.keys([["Cancelar", "back", modal.close], ["Pagar", "bank", func() -> void:
		var chosen := count.get_selected_id()
		modal.close()
		orders.pay_ahead(int(loan["id"]), chosen), SolidKey.Tone.GOLD]])[1]
	var say := func() -> void:
		var cost: int = amount.call()
		pay.disabled = cost > data.my_cash()
		sum.text = "Você só tem %s." % GameClient.format_money(data.my_cash()) if pay.disabled else "Você paga %s agora." % GameClient.format_money(cost)
	count.item_selected.connect(say.unbind(1))
	say.call()


static func _loan(data: MatchData, about: Variant) -> Dictionary:
	for loan: Dictionary in data.my_loans():
		if int(loan["borrower"]) == data.me and (about == null or int(loan["id"]) == int(about)):
			return loan
	return {}
