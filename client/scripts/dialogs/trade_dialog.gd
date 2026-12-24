class_name TradeDialog
extends RefCounted
## Builds the terms of an offer, a counteroffer, a cover or a sale announcement: two columns,
## what one side hands over and what it wants. The exact sentence is always under them.

enum Mode { OFFER, COUNTER, COVER, SALE }

const CENTS_PER_THOUSAND := 100_000
const PERKS: Array[Dictionary] = [
	{"text": "sem vantagem"}, {"text": "1 visita grátis", "visits": 1}, {"text": "3 visitas grátis", "visits": 3}, {"text": "5 visitas grátis", "visits": 5},
	{"text": "10% do aluguel", "bps": 1000}, {"text": "20% do aluguel", "bps": 2000}, {"text": "30% do aluguel", "bps": 3000}, {"text": "50% do aluguel", "bps": 5000},
]
const TITLES: Dictionary[Mode, String] = {Mode.OFFER: "Proposta pública", Mode.COUNTER: "Contraproposta", Mode.COVER: "Eu cubro!", Mode.SALE: "Anúncio de venda"}
const SUBMITS: Dictionary[Mode, String] = {Mode.OFFER: "Publicar proposta", Mode.COUNTER: "Enviar contraproposta", Mode.COVER: "Entrar na disputa", Mode.SALE: "Publicar anúncio"}

var cash: SpinBox
var change: SpinBox
var submit: Button
## Property number to its box, on each side.
var gives_boxes: Dictionary[int, CheckBox] = {}
var wants_boxes: Dictionary[int, CheckBox] = {}

var _modal: Modal
var _data: MatchData
var _orders: Orders
var _mode: Mode
var _negotiation: Dictionary = {}
var _owner := MatchData.NOBODY
var _buyer := MatchData.NOBODY
var _cards: Dictionary[int, CheckBox] = {}
var _loans: Dictionary[int, CheckBox] = {}
var _perks: Array[Array] = []
## What the current offer already has on each side. A counteroffer starts from it, and whatever
## belongs to the other person and cannot be edited here goes on untouched.
var _now_gives: Dictionary = {}
var _now_receives: Dictionary = {}
var _sentence: Label
var _left: VBoxContainer
var _right: VBoxContainer


## `about` may bring the owner, one property, or the negotiation being answered.
static func open(on: Node, data: MatchData, orders: Orders, mode: Mode, about: Dictionary) -> TradeDialog:
	var dialog := TradeDialog.new()
	dialog._data = data
	dialog._orders = orders
	dialog._mode = mode
	dialog._negotiation = about.get("negotiation", {})
	dialog._start(on, about)
	return dialog


func is_open() -> bool:
	return is_instance_valid(_modal) and not _modal.is_queued_for_deletion()


func _start(on: Node, about: Dictionary) -> void:
	_modal = Modal.open(on, TITLES[_mode], 820, 620, Palette.STRIKE if _mode == Mode.COVER else Palette.CLOCK)
	_modal.tree_exited.connect(func() -> void: _modal = null)
	match _mode:
		Mode.OFFER:
			_buyer = _data.me
			_owner = about.get("owner", MatchData.NOBODY)
			if _owner == MatchData.NOBODY:
				_owner = _first_rival()
			if _owner == MatchData.NOBODY:
				_modal.paper.write("Ninguém tem rua ainda. Volte quando alguém comprar alguma coisa.", &"Heading")
				return
			_add_people()
		Mode.SALE:
			_owner = _data.me
		_:
			_owner = _negotiation["owner"]
			_buyer = _negotiation["offers"][0]["buyer"] if _mode == Mode.COUNTER else _data.me
	var body := _modal.columns()
	_left = _column(body)
	_right = _column(body)
	_sentence = _modal.paper.write("", &"Strong")
	submit = _modal.keys([["Cancelar", _modal.close], [SUBMITS[_mode], _submit, &"ShoutButton" if _mode == Mode.COVER else &"ActionButton"]])[1]
	_fill(about.get("property", MatchData.NOBODY))


func _first_rival() -> int:
	for player: Dictionary in _data.view["players"]:
		var id: int = player["id"]
		if id != _data.me and not _data.properties_of(id).is_empty():
			return id
	return MatchData.NOBODY


func _add_people() -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	for player: Dictionary in _data.view["players"]:
		var id: int = player["id"]
		if id == _data.me or player["bankrupt"]:
			continue
		var tab := Button.new()
		tab.text = _data.player_name(id)
		tab.theme_type_variation = &"TabButton"
		tab.toggle_mode = true
		tab.button_pressed = id == _owner
		tab.disabled = _data.properties_of(id).is_empty()
		tab.pressed.connect(func() -> void:
			_owner = id
			for other: Button in line.get_children():
				other.set_pressed_no_signal(other == tab)
			_fill(MatchData.NOBODY))
		line.add_child(tab)
	_modal.paper.put(line)


func _column(body: HBoxContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 318 if _mode == Mode.OFFER else 362)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	scroll.add_child(column)
	body.add_child(scroll)
	return column


## The left column is always what the buyer hands over, and the right one what the owner does.
func _fill(wanted: int) -> void:
	for column: VBoxContainer in [_left, _right]:
		for child: Node in column.get_children():
			child.queue_free()
	gives_boxes.clear()
	wants_boxes.clear()
	_cards.clear()
	_loans.clear()
	_perks.clear()
	var i_buy := _buyer == _data.me
	var i_own := _owner == _data.me
	_head(_left, "Você entrega" if i_buy else ("Quem comprar entrega" if _buyer == MatchData.NOBODY else "%s entrega" % _data.player_name(_buyer)))
	_head(_right, "Você entrega" if i_own else "%s entrega" % _data.player_name(_owner))
	if not _negotiation.is_empty():
		var now: Dictionary = _negotiation["offers"][0]["terms"]
		_now_receives = now["receives"]
		# Who covers only follows the price. The rest was in somebody else's pocket.
		_now_gives = now["gives"] if _mode == Mode.COUNTER else {"cash": now["gives"]["cash"]}
	cash = _money(_left, _now_gives.get("cash", 0))
	change = _money(_right, _now_receives.get("cash", 0))
	if _buyer != MatchData.NOBODY:
		_streets(_left, _buyer, gives_boxes, _now_gives.get("properties", []), false)
	_streets(_right, _owner, wants_boxes, _now_receives.get("properties", [wanted]), not _negotiation.is_empty())
	if i_buy:
		_papers(_left, _now_gives)
	if i_own:
		_papers(_right, _now_receives)
	if _buyer != MatchData.NOBODY:
		_perk(_left, _buyer, true)
	_perk(_right, _owner, false)
	if _mode in [Mode.OFFER, Mode.SALE] and wanted != MatchData.NOBODY:
		cash.value = _data.quote(wanted) / CENTS_PER_THOUSAND
	_say()
	cash.get_line_edit().grab_focus.call_deferred()


func _head(column: VBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"Heading"
	column.add_child(label)


func _money(column: VBoxContainer, cents: int) -> SpinBox:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	var box := SpinBox.new()
	box.max_value = 1e9
	box.step = 10
	box.custom_arrow_step = 10
	box.prefix = "R$"
	box.suffix = "mil"
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.value = cents / CENTS_PER_THOUSAND
	box.value_changed.connect(_say.unbind(1))
	line.add_child(box)
	for step: int in [50, 100]:
		var more := Button.new()
		more.text = "+%d" % step
		more.theme_type_variation = &"LineButton"
		more.pressed.connect(func() -> void: box.value += step)
		line.add_child(more)
	column.add_child(line)
	return box


func _streets(column: VBoxContainer, holder: int, boxes: Dictionary[int, CheckBox], chosen: Array, fixed: bool) -> void:
	for property: int in _data.properties_of(holder):
		if fixed and property not in chosen:
			continue
		var box := CheckBox.new()
		var pledged: bool = _data.title(property).get("mortgaged", false)
		box.text = "%s (%s)" % [_data.property_short(property), "em garantia" if pledged else GameClient.short_money(_data.quote(property))]
		box.button_pressed = property in chosen
		box.disabled = fixed or pledged
		box.toggled.connect(_say.unbind(1))
		boxes[property] = box
		var line := HBoxContainer.new()
		var band := ColorRect.new()
		band.color = _data.property_color(property)
		band.custom_minimum_size = Vector2(8, 0)
		line.add_child(band)
		line.add_child(box)
		column.add_child(line)


## Only I know my cards and my credits, so only I can offer them.
func _papers(column: VBoxContainer, now: Dictionary) -> void:
	for card: Dictionary in _data.my_cards():
		var box := CheckBox.new()
		box.text = "Carta %s" % Cards.title(card["code"])
		box.button_pressed = int(card["id"]) in now.get("cards", [])
		box.toggled.connect(_say.unbind(1))
		_cards[int(card["id"])] = box
		column.add_child(box)
	for loan: Dictionary in _data.my_loans():
		if loan["lender"] != null and int(loan["lender"]) == _data.me:
			var box := CheckBox.new()
			box.text = "Crédito: %s deve %d de %s" % [_data.player_name(loan["borrower"]), int(loan["remaining"]), GameClient.short_money(loan["installment"])]
			box.button_pressed = int(loan["id"]) in now.get("loans", [])
			box.toggled.connect(_say.unbind(1))
			_loans[int(loan["id"])] = box
			column.add_child(box)


func _perk(column: VBoxContainer, holder: int, by_buyer: bool) -> void:
	var streets := _data.properties_of(holder).filter(func(property: int) -> bool: return not _data.is_company(property))
	if streets.is_empty():
		return
	var where := OptionButton.new()
	var what := OptionButton.new()
	for property: int in streets:
		where.add_item(_data.property_short(property), property)
	for index: int in PERKS.size():
		what.add_item(PERKS[index]["text"], index)
	_select_perk(where, what, _now_gives if by_buyer else _now_receives)
	for choice: OptionButton in [what, where]:
		choice.item_selected.connect(_say.unbind(1))
		choice.clip_text = true
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := HBoxContainer.new()
	line.add_child(what)
	line.add_child(where)
	column.add_child(line)
	_perks.append([where, what, by_buyer])


func _select_perk(where: OptionButton, what: OptionButton, now: Dictionary) -> void:
	for index: int in PERKS.size():
		for item: Dictionary in now.get("passes", []) + now.get("shares", []):
			if (PERKS[index].has("visits") and item.get("visits") == PERKS[index]["visits"]) or (PERKS[index].has("bps") and item.get("bps") == PERKS[index]["bps"]):
				what.select(index)
				where.select(maxi(0, where.get_item_index(item["property"])))


func terms() -> Dictionary:
	var i_buy := _buyer == _data.me
	var gives := Orders.bundle(int(cash.value) * CENTS_PER_THOUSAND, _checked(gives_boxes))
	var receives := Orders.bundle(int(change.value) * CENTS_PER_THOUSAND, _checked(wants_boxes))
	var my_side := gives if i_buy else receives
	var other_side := receives if i_buy else gives
	var other_now := _now_receives if i_buy else _now_gives
	my_side["cards"] = _checked(_cards)
	my_side["loans"] = _checked(_loans)
	other_side["cards"] = other_now.get("cards", [])
	other_side["loans"] = other_now.get("loans", [])
	for perk: Array in _perks:
		var chosen: Dictionary = PERKS[(perk[1] as OptionButton).get_selected_id()]
		var side := gives if perk[2] else receives
		var property := (perk[0] as OptionButton).get_selected_id()
		if chosen.has("visits"):
			side["passes"] = [{"property": property, "visits": chosen["visits"]}]
		elif chosen.has("bps"):
			side["shares"] = [{"property": property, "bps": chosen["bps"]}]
	return Orders.terms(gives, receives)


func _checked(boxes: Dictionary[int, CheckBox]) -> Array:
	return boxes.keys().filter(func(id: int) -> bool: return boxes[id].button_pressed)


func _say() -> void:
	var deal := terms()
	var gives := _data.describe_side(deal["gives"])
	var wants := _data.describe_side(deal["receives"])
	var who := "Você entrega" if _buyer == _data.me else ("Quem comprar entrega" if _buyer == MatchData.NOBODY else "%s entrega" % _data.player_name(_buyer))
	_sentence.text = "%s %s e recebe %s." % [who, "nada" if gives.is_empty() else ", ".join(gives), "nada" if wants.is_empty() else ", ".join(wants)]
	submit.disabled = wants.is_empty()


func _submit() -> void:
	var deal := terms()
	match _mode:
		Mode.OFFER:
			_orders.publish_offer(_owner, deal)
		Mode.SALE:
			_orders.publish_sale(deal)
		Mode.COUNTER:
			_orders.counter_offer(_negotiation, deal)
		Mode.COVER:
			_orders.intervene(_negotiation, deal)
	_modal.close()
