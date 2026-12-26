class_name TradeDialog
extends RefCounted
## Builds the terms of an offer, a counteroffer, a cover or a sale announcement: two columns,
## what one side hands over and what it wants. The exact sentence is always under them.

enum Mode { OFFER, COUNTER, COVER, SALE }

const SIDE := Vector2(1060, 624)
const PERKS: Array[Dictionary] = [
	{"text": "sem vantagem"}, {"text": "1 visita grátis", "visits": 1}, {"text": "3 visitas grátis", "visits": 3}, {"text": "5 visitas grátis", "visits": 5},
	{"text": "10% do aluguel", "bps": 1000}, {"text": "20% do aluguel", "bps": 2000}, {"text": "30% do aluguel", "bps": 3000}, {"text": "50% do aluguel", "bps": 5000},
]
const TITLES: Dictionary[Mode, String] = {Mode.OFFER: "Negociar", Mode.COUNTER: "Contraproposta", Mode.COVER: "Eu cubro!", Mode.SALE: "Anunciar venda"}
const EMBLEMS: Dictionary[Mode, StringName] = {Mode.OFFER: &"trade", Mode.COUNTER: &"trade", Mode.COVER: &"megaphone", Mode.SALE: &"megaphone"}
const HONOR := "Quem oferece tem que honrar: vale por uma rodada inteira e, se faltar dinheiro na hora de fechar, vira dívida."
const SUBMITS: Dictionary[Mode, String] = {Mode.OFFER: "Publicar proposta", Mode.COUNTER: "Enviar contraproposta", Mode.COVER: "Entrar na disputa", Mode.SALE: "Publicar anúncio"}

var cash: MoneyField
var change: MoneyField
var submit: SolidKey
## Property number to its box, on each side.
var gives_boxes: Dictionary[int, TickRow] = {}
var wants_boxes: Dictionary[int, TickRow] = {}

var _modal: Modal
var _data: MatchData
var _orders: Orders
var _mode: Mode
var _negotiation: Dictionary = {}
var _owner := MatchData.NOBODY
var _buyer := MatchData.NOBODY
var _cards: Dictionary[int, TickRow] = {}
var _loans: Dictionary[int, TickRow] = {}
var _perks: Array[Array] = []
## What the current offer already has on each side. A counteroffer starts from it, and whatever
## belongs to the other person and cannot be edited here goes on untouched.
var _now_gives: Dictionary = {}
var _now_receives: Dictionary = {}
var _sentence: Label
var _left: CardBox
var _right: CardBox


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
	_modal = Modal.open(on, TITLES[_mode], EMBLEMS[_mode], SIDE)
	_modal.tree_exited.connect(func() -> void: _modal = null)
	match _mode:
		Mode.OFFER:
			_buyer = _data.me
			_owner = about.get("owner", MatchData.NOBODY)
			if _owner == MatchData.NOBODY:
				_owner = _first_rival()
			if _owner == MatchData.NOBODY:
				CardBox.words(_modal.body, "Ninguém tem rua ainda.", &"Title")
				CardBox.words(_modal.body, "Volte quando alguém comprar alguma coisa.")
				return
			_add_people()
		Mode.SALE:
			_owner = _data.me
		_:
			_owner = _negotiation["owner"]
			_buyer = _negotiation["offers"][0]["buyer"] if _mode == Mode.COUNTER else _data.me
	var line := _modal.columns(16)
	_left = _side(line)
	_right = _side(line)
	_sentence = _modal.sentence()
	if _mode != Mode.SALE:
		var warning := CardBox.words(_modal.frame.body, HONOR, &"Small")
		warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	submit = _modal.keys([["Cancelar", "back", _modal.close], [SUBMITS[_mode], "megaphone", _submit, SolidKey.Tone.RED if _mode == Mode.COVER else SolidKey.Tone.GOLD]])[1]
	_fill(about.get("property", MatchData.NOBODY))


func _first_rival() -> int:
	for player: Dictionary in _data.view["players"]:
		var id: int = player["id"]
		if id != _data.me and not _data.properties_of(id).is_empty():
			return id
	return MatchData.NOBODY


func _add_people() -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	for player: Dictionary in _data.view["players"]:
		var id: int = player["id"]
		if id == _data.me or player["bankrupt"]:
			continue
		var tab := PersonKey.create(_data.player_name(id), _data.character(id), func() -> void:
			_owner = id
			for other: PersonKey in line.get_children():
				other.is_on = other.get_meta(&"player") == id
			_fill(MatchData.NOBODY))
		tab.set_meta(&"player", id)
		tab.is_on = id == _owner
		tab.disabled = _data.properties_of(id).is_empty()
		line.add_child(tab)
	_modal.body.add_child(line)


## One side of the deal. The head and the money stay; the titles scroll.
func _side(line: HBoxContainer) -> CardBox:
	var card := CardBox.create()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	line.add_child(card)
	return card


## The left column is always what the buyer hands over, and the right one what the owner does.
func _fill(wanted: int) -> void:
	for card: CardBox in [_left, _right]:
		for child: Node in card.body.get_children():
			card.body.remove_child(child)
			child.queue_free()
	gives_boxes.clear()
	wants_boxes.clear()
	_cards.clear()
	_loans.clear()
	_perks.clear()
	var i_buy := _buyer == _data.me
	var i_own := _owner == _data.me
	_left.head("Você entrega" if i_buy else ("Quem comprar entrega" if _buyer == MatchData.NOBODY else "%s entrega" % _data.player_name(_buyer)),
		Palette.CLOCK if _buyer == MatchData.NOBODY else _data.player_color(_buyer), "people" if _buyer == MatchData.NOBODY else "", _data.character(_buyer))
	_right.head("Você entrega" if i_own else "%s entrega" % _data.player_name(_owner), _data.player_color(_owner), "", _data.character(_owner))
	if not _negotiation.is_empty():
		var now: Dictionary = _negotiation["offers"][0]["terms"]
		_now_receives = now["receives"]
		# Who covers only follows the price. The rest was in somebody else's pocket.
		_now_gives = now["gives"] if _mode == Mode.COUNTER else {"cash": _highest_bid()}
	cash = _money(_left, _now_gives.get("cash", 0), i_buy)
	change = _money(_right, _now_receives.get("cash", 0), i_own)
	var gives_list := _list(_left)
	var wants_list := _list(_right)
	if _buyer != MatchData.NOBODY:
		_streets(gives_list, _buyer, gives_boxes, _now_gives.get("properties", []), false)
	_streets(wants_list, _owner, wants_boxes, _now_receives.get("properties", [wanted]), not _negotiation.is_empty())
	if _buyer == MatchData.NOBODY:
		CardBox.words(gives_list, "Quando alguém aceitar, os outros têm 20 segundos para cobrir.", &"Small")
	if i_buy:
		_papers(gives_list, _now_gives)
	if i_own:
		_papers(wants_list, _now_receives)
	if _buyer != MatchData.NOBODY:
		_perk(_left, _buyer, true)
	_perk(_right, _owner, false)
	if _mode in [Mode.OFFER, Mode.SALE] and wanted != MatchData.NOBODY:
		# As much of the quote as there is, in whole thousands.
		var price := _data.quote(wanted) if _mode == Mode.SALE else mini(_data.quote(wanted), _data.my_cash())
		cash.cents = price / MoneyField.THOUSAND * MoneyField.THOUSAND
	_say()
	cash.focus.call_deferred()


## Nobody covers with less than what is already on the table without wanting to.
func _highest_bid() -> int:
	var most := 0
	for offer: Dictionary in _negotiation["offers"]:
		most = maxi(most, int(offer["terms"]["gives"]["cash"]))
	return most


## `is_mine` money may not go beyond what I have. About the others nothing is known.
func _money(card: CardBox, cents: int, is_mine: bool) -> MoneyField:
	var field := MoneyField.create(cents)
	if is_mine:
		field.limit = _data.my_cash()
	field.changed.connect(_say)
	card.body.add_child(field)
	return field


func _list(card: CardBox) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation", 0)
	scroll.add_child(list)
	card.body.add_child(scroll)
	return list


func _streets(list: VBoxContainer, holder: int, boxes: Dictionary[int, TickRow], chosen: Array, fixed: bool) -> void:
	for property: int in _data.properties_of(holder):
		if fixed and property not in chosen:
			continue
		var pledged: bool = _data.title(property).get("mortgaged", false)
		var row := TickRow.create(_data.property_short(property), "em garantia" if pledged else GameClient.short_money(_data.quote(property)), _data.property_color(property))
		row.button_pressed = property in chosen
		row.disabled = fixed or pledged
		row.toggled.connect(_say.unbind(1))
		boxes[property] = row
		list.add_child(row)


## Only I know my cards and my credits, so only I can offer them.
func _papers(list: VBoxContainer, now: Dictionary) -> void:
	for card: Dictionary in _data.my_cards():
		var id := int(card["id"])
		_cards[id] = _paper(list, Cards.title(card["code"]), "carta", Cards.FAMILY_COLORS[Cards.face(card["code"]).family], id in now.get("cards", []))
	for loan: Dictionary in _data.my_loans():
		if loan["lender"] != null and int(loan["lender"]) == _data.me:
			var id := int(loan["id"])
			var title := "Crédito: %s deve %d × %s" % [_data.player_name(loan["borrower"]), int(loan["remaining"]), GameClient.short_money(loan["installment"])]
			_loans[id] = _paper(list, title, "", Palette.SIGNED, id in now.get("loans", []))


func _paper(list: VBoxContainer, title: String, value: String, color: Color, is_in: bool) -> TickRow:
	var row := TickRow.create(title, value, color)
	row.button_pressed = is_in
	row.toggled.connect(_say.unbind(1))
	list.add_child(row)
	return row


func _perk(card: CardBox, holder: int, by_buyer: bool) -> void:
	var streets := _data.properties_of(holder).filter(func(property: int) -> bool: return not _data.is_company(property))
	if streets.is_empty():
		return
	var what := Modal.choice(range(PERKS.size()).map(func(index: int) -> Array: return [PERKS[index]["text"], index]), _say)
	var where := Modal.choice(streets.map(func(property: int) -> Array: return [_data.property_short(property), property]), _say)
	_select_perk(where, what, _now_gives if by_buyer else _now_receives)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	line.add_child(what)
	line.add_child(where)
	card.body.add_child(line)
	_perks.append([where, what, by_buyer])


func _select_perk(where: OptionButton, what: OptionButton, now: Dictionary) -> void:
	for index: int in PERKS.size():
		for item: Dictionary in now.get("passes", []) + now.get("shares", []):
			if (PERKS[index].has("visits") and item.get("visits") == PERKS[index]["visits"]) or (PERKS[index].has("bps") and item.get("bps") == PERKS[index]["bps"]):
				what.select(index)
				where.select(maxi(0, where.get_item_index(item["property"])))


func terms() -> Dictionary:
	var i_buy := _buyer == _data.me
	var gives := Orders.bundle(cash.cents, _checked(gives_boxes))
	var receives := Orders.bundle(change.cents, _checked(wants_boxes))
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


func _checked(boxes: Dictionary[int, TickRow]) -> Array:
	return boxes.keys().filter(func(id: int) -> bool: return boxes[id].button_pressed)


func _say() -> void:
	if change == null:
		return
	var deal := terms()
	var gives := _data.describe_side(deal["gives"])
	var wants := _data.describe_side(deal["receives"])
	var who := "Você entrega" if _buyer == _data.me else ("Quem comprar entrega" if _buyer == MatchData.NOBODY else "%s entrega" % _data.player_name(_buyer))
	_sentence.text = "%s %s e recebe %s." % [who, "nada" if gives.is_empty() else ", ".join(gives), "nada" if wants.is_empty() else ", ".join(wants)]
	var is_broke := cash.is_over() or change.is_over()
	if is_broke:
		_sentence.text = "Você só tem %s. Baixe o valor para enviar." % GameClient.format_money(_data.my_cash())
	# Who covers has to beat the money on the table, or put something else with it.
	var extras := (deal["gives"] as Dictionary).merged({"cash": 0}, true)
	var is_low := _mode == Mode.COVER and cash.cents <= _highest_bid() and _data.describe_side(extras).is_empty()
	if is_low and not is_broke:
		_sentence.text = "O maior lance é %s. Para cobrir, tem que passar disso." % GameClient.format_money(_highest_bid())
	var is_out := _mode in [Mode.OFFER, Mode.SALE] and _data.proposals_left() == 0
	if is_out:
		_sentence.text = Messages.of("proposal_limit")
	submit.disabled = wants.is_empty() or is_broke or is_low or is_out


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
