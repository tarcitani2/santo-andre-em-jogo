class_name BankSaleDialog
extends RefCounted
## Hands streets and companies to the bank, for less than they are worth. The prices come ready
## from the server.

const SIDE := Vector2(700, 610)
const LIST_TALL := 250.0


## `chosen` is the property that starts marked, or nothing.
static func open(on: Node, data: MatchData, orders: Orders, chosen: Variant) -> void:
	var modal := Modal.open(on, "Vender ao banco", &"bank", SIDE, true)
	var rows: Dictionary[int, TickRow] = {}
	for property: int in data.properties_of(data.me):
		if data.bank_price(property) == MatchData.NO_PRICE:
			continue
		var row := TickRow.create(data.property_short(property), GameClient.format_money(data.bank_price(property)), data.property_color(property))
		row.button_pressed = chosen is int and property == int(chosen)
		rows[property] = row
	if rows.is_empty():
		CardBox.words(modal.body, "Você não tem nada para vender agora.", &"Title")
		return
	CardBox.words(modal.body, "O banco paga metade da cotação e metade do que as obras custaram. Vender para um amigo rende mais.", &"Strong")
	var card := CardBox.create()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(LIST_TALL, rows.size() * TickRow.TALL)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation", 0)
	scroll.add_child(list)
	card.body.add_child(scroll)
	modal.body.add_child(card)
	var sum := modal.sentence()
	var marked := func() -> Array:
		return rows.keys().filter(func(property: int) -> bool: return rows[property].button_pressed)
	var sell := modal.keys([["Cancelar", "back", modal.close], ["Vender ao banco", "bank", func() -> void:
		var sold: Array = marked.call()
		modal.close()
		for property: int in sold:
			orders.sell_to_bank(property), SolidKey.Tone.RED]])[1]
	var say := func() -> void:
		var sold: Array = marked.call()
		var total: int = sold.reduce(func(so_far: int, property: int) -> int: return so_far + data.bank_price(property), 0)
		var has_partner := sold.any(func(property: int) -> bool: return not (data.title(property).get("shares", []) as Array).is_empty())
		sell.disabled = sold.is_empty()
		sum.text = "Marque o que quer vender." if sold.is_empty() else "O banco paga %s. Não tem volta: %s." % [
			GameClient.format_money(total), "seus sócios levam a parte deles" if has_partner else "fica livre para qualquer um comprar"]
	for property: int in rows:
		rows[property].toggled.connect(say.unbind(1))
		list.add_child(rows[property])
	say.call()
