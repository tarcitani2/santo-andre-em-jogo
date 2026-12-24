class_name Desk
extends VBoxContainer
## The right side of the table: my wallet, my tools, one paper at a time and the action of the
## moment, always in the same place. The paper is chosen by what matters most right now.

## Something that needs a dialog: its name and what it is about.
signal wants(dialog: StringName, about: Variant)
signal last_seconds(second: int)

const QUIET_MS := 350
const KIND_NAMES: Dictionary[String, String] = {
	"residential": "Residencial", "commercial": "Comercial", "industrial": "Industrial", "entertainment": "Entretenimento",
}
const SPACE_NOTES: Dictionary[String, String] = {
	"start": "Quem passa por aqui recebe o salário, uma vez por volta.",
	"chance": "Tire uma carta. Pode ser dinheiro, pode ser cadeia.",
	"city_event": "Alguma coisa acontece com a cidade inteira.",
	"jail": "Quem para aqui está só de visita. Quem está preso recebe aluguel, mas não anda, não compra e não constrói.",
	"go_to_jail": "Vai direto para a prisão, sem passar pelo Início.",
	"rest": "Ninguém cobra nada hoje.",
	"tax": "O banco cobra na hora.",
	"refund": "O banco devolve na hora.",
}

var orders: Orders

var _data: MatchData
var _selected := MatchData.NOBODY
var _paused := false
var _main: Callable
var _second: Callable
var _main_text := ""
## A key that has just changed its meaning does not listen yet, so nobody accepts a deal
## while trying to roll the dice.
var _quiet_until_ms := 0
var _window_length: Dictionary[int, int] = {}

@onready var wallet: Wallet = %Wallet
@onready var tools: HBoxContainer = %Tools
@onready var paper: Paper = %Sheet
@onready var clock: Countdown = %Clock
@onready var hint: Label = %Hint
@onready var main_button: Button = %MainAction
@onready var second_button: Button = %SecondAction

var _cards_key: ToolKey
var _inbox_key: ToolKey


func _ready() -> void:
	main_button.pressed.connect(func() -> void: _send(_main, main_button))
	second_button.pressed.connect(func() -> void: _send(_second, second_button))
	clock.last_seconds.connect(last_seconds.emit)
	tools.add_child(ToolKey.create("trade", "Negociar", wants.emit.bind(&"trade", {})))
	_inbox_key = ToolKey.create("fine", "Propostas", wants.emit.bind(&"inbox", null))
	tools.add_child(_inbox_key)
	_cards_key = ToolKey.create("cards", "Cartas", wants.emit.bind(&"hand", null))
	tools.add_child(_cards_key)
	tools.add_child(ToolKey.create("bank", "Banco", wants.emit.bind(&"bank", null)))
	tools.add_child(ToolKey.create("menu", "Mais", wants.emit.bind(&"more", null)))


func start(data: MatchData) -> void:
	_data = data
	_selected = MatchData.NOBODY
	_window_length.clear()
	wallet.start(data)
	refresh(data, false)


## Reads one space until something more important needs the paper.
func inspect(space: int) -> void:
	_selected = MatchData.NOBODY if space == _selected else space
	refresh(_data, _paused)


func forget_selection() -> void:
	_selected = MatchData.NOBODY


## Space being read, or NOBODY.
func selected_space() -> int:
	return _selected


## Space that the frame of the screen should point at.
func focus_space() -> int:
	if _selected != MatchData.NOBODY:
		return _selected
	var hot := _data.hot_negotiation()
	if not hot.is_empty():
		return _data.space_of(hot["subject"][0])
	return _data.player(_data.turn()).get("position", 0)


func refresh(data: MatchData, paused: bool) -> void:
	_data = data
	_paused = paused
	wallet.refresh(data)
	_cards_key.badge = data.my_cards().size()
	_inbox_key.badge = waiting_for_me().size()
	clock.hide()
	hint.text = ""
	var before := [main_button.text, second_button.text]
	_choose_paper()
	_choose_actions()
	if [main_button.text, second_button.text] != before:
		_quiet_until_ms = Time.get_ticks_msec() + QUIET_MS


## What deserves to be read now, from the most to the least urgent.
func _choose_paper() -> void:
	var attack: Variant = _data.view.get("attack")
	var hot := _data.hot_negotiation()
	var asked := _offer_for_me()
	paper.tab_note = ""
	if attack != null:
		paper.start("attack")
		_write_attack(attack)
	elif _selected != MatchData.NOBODY:
		paper.start("space %d" % _selected)
		_write_space(_selected)
		paper.button("Voltar", inspect.bind(_selected))
	elif not hot.is_empty():
		paper.start("deal %d" % int(hot["id"]))
		_write_deal(hot)
	elif not asked.is_empty():
		paper.start("deal %d" % int(asked["id"]))
		_write_deal(asked)
	elif _data.phase_kind() == "awaiting_payment":
		paper.start("debt")
		_write_debt()
	else:
		var here: int = _data.player(_data.turn())["position"]
		paper.start("space %d" % here)
		_write_space(here)


## The two keys under the paper. An offer never takes the place of one's own turn: it is
## answered on the paper itself.
func _choose_actions() -> void:
	_set_actions()
	var hot := _data.hot_negotiation()
	var i_own: bool = not hot.is_empty() and hot["owner"] == _data.me
	if _data.is_bankrupt(_data.me):
		hint.text = "Você faliu. Dá para ficar e assistir."
	elif _data.view.get("attack") != null:
		_offer_defense()
	elif not hot.is_empty() and hot["stage"]["stage"] == "window":
		var left: int = hot["stage"]["remaining_ms"]
		_window_length[hot["id"]] = maxi(_window_length.get(hot["id"], 0), left)
		clock.start(left, _window_length[hot["id"]], _paused, "Alguém paga mais?")
		if i_own:
			hint.text = "Você pré-aceitou. Espere o relógio: quem cobrir entra na sua escolha."
		else:
			_set_actions("Eu cubro!", wants.emit.bind(&"cover", hot), "", Callable(), &"ShoutButton")
	elif i_own:
		hint.text = "O tempo acabou. A escolha é sua, e não precisa ser a maior."
		_set_actions("", Callable(), "Não vender", orders.keep_property.bind(hot))
	elif _data.phase_kind() == "awaiting_payment":
		_offer_debt_actions()
	else:
		_offer_turn_actions()


## Everything that waits for an answer of mine, for the badge and for the inbox.
func waiting_for_me() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for item: Dictionary in _data.negotiations():
		if item["stage"]["stage"] == "open" and int(item["stage"]["awaiting"]) == _data.me:
			items.append({"kind": "offer", "item": item})
		elif item["stage"]["stage"] == "deciding" and item["owner"] == _data.me:
			items.append({"kind": "offer", "item": item})
	for item: Dictionary in _data.view.get("permit_requests", []):
		if _data.owner_of(item["neighbor"]) == _data.me:
			items.append({"kind": "permit", "item": item})
	for item: Dictionary in _data.view.get("loan_proposals", []):
		if int(item["by"]) != _data.me and _data.me in [int(item["lender"]), int(item["borrower"])]:
			items.append({"kind": "loan", "item": item})
	return items


## True for an instant after a key or the paper became something else.
func is_quiet() -> bool:
	return Time.get_ticks_msec() < _quiet_until_ms or paper.is_quiet()


## A refused command gives the buttons back.
func release() -> void:
	main_button.text = _main_text
	for key: Button in [main_button, second_button]:
		key.disabled = false


func hold(paused: bool) -> void:
	_paused = paused
	clock.hold(paused)


func _offer_for_me() -> Dictionary:
	for item: Dictionary in _data.negotiations():
		if item["stage"]["stage"] == "open" and int(item["stage"]["awaiting"]) == _data.me:
			return item
	return {}


# --- Papers ---

func _write_space(space: int) -> void:
	var property := _data.property_at(space)
	if property != MatchData.NOBODY:
		_write_deed(property)
		return
	var item: Dictionary = _data.spaces()[space]
	var kind: String = item["kind"]
	paper.tab_text = "Casa %02d" % (space + 1)
	paper.tab_color = Ring.SPECIAL_COLORS[kind]
	paper.put(Emblem.create(kind, Ring.SPECIAL_COLORS[kind], 104.0))
	paper.write(item["name"], &"Title")
	paper.write(SPACE_NOTES.get(kind, ""))
	if item.has("amount"):
		paper.dash()
		paper.row("Valor", GameClient.format_money(item["amount"]), true)
	if kind == "jail":
		for player: Dictionary in _data.view["players"]:
			if player.get("jailed") != null:
				paper.dash()
				paper.row("%s está preso" % _data.player_name(player["id"]), "%d turnos" % int(player["jailed"]))


func _write_deed(property: int) -> void:
	var title := _data.title(property)
	var holder := _data.owner_of(property)
	var is_street := not _data.is_company(property)
	paper.tab_text = "Título de posse"
	paper.tab_note = "À venda" if holder == MatchData.NOBODY else _data.you_or_name(holder)
	paper.tab_color = Palette.CLOCK if holder == MatchData.NOBODY else _data.player_color(holder)
	paper.put(StreetPlate.create(property, _data))
	paper.write(_data.deed(property).get("note", ""), &"Small")
	paper.dash()
	paper.row("Cotação", GameClient.format_money(title["quote"]), true)
	if is_street:
		paper.row("Aluguel por visita", GameClient.format_money(title["rent"]))
	else:
		paper.row("Tarifa por ponto", GameClient.format_money(title["rent"]))
	var building: Variant = title.get("building")
	if building != null:
		paper.row("Obra %s" % KIND_NAMES[building["kind"]].to_lower(), "nível %d de 3" % int(building["level"]))
	for share: Dictionary in title.get("shares", []):
		paper.row("%s recebe" % _data.you_or_name(share["player"]), "%d%% do aluguel" % (int(share["bps"]) / 100))
	for item: Dictionary in title.get("passes", []):
		paper.row("%s tem passe livre" % _data.you_or_name(item["player"]), "%d visitas" % int(item["visits"]))
	if title.get("mortgaged", false):
		paper.row("Situação", "em garantia")
	for effect: Dictionary in title.get("effects", []):
		paper.row(Cards.title(effect["code"]), "mais %d rodadas" % int(effect["rounds_left"]))
	_write_deed_actions(property, holder, title)


func _write_deed_actions(property: int, holder: int, title: Dictionary) -> void:
	var may_manage := _data.is_my_turn() and _data.phase_kind() in ["awaiting_roll", "awaiting_end_turn"] and not _paused
	if holder == MatchData.NOBODY:
		return
	paper.dash()
	if holder != _data.me:
		for sale: Dictionary in _data.sales():
			if property in sale["terms"]["receives"]["properties"]:
				paper.write("Anunciada por %s." % ", ".join(_data.describe_side(sale["terms"]["gives"], sale.get("shown", {}))))
				paper.button("Aceitar o anúncio", orders.accept_sale.bind(int(sale["id"])), &"ActionButton", not _paused)
		paper.button("Propor negócio", wants.emit.bind(&"trade", {"owner": holder, "property": property}), &"LineButton", not _paused)
		return
	if not (title.get("build_options", []) as Array).is_empty():
		paper.button("Construir", wants.emit.bind(&"works", property), &"LineButton", may_manage)
	for neighbor: int in title.get("missing_permits", []):
		paper.button("Pedir licença a %s" % _data.player_name(_data.owner_of(neighbor)), wants.emit.bind(&"permit", {"property": property, "neighbor": neighbor}))
	if title.get("sell_value") != null:
		paper.button("Vender um nível por %s" % GameClient.short_money(title["sell_value"]), orders.sell_building.bind(property), &"LineButton", _data.is_my_turn() and not _paused)
	paper.button("Anunciar venda", wants.emit.bind(&"sale", property), &"LineButton", not _paused)


## The contract everybody reads. Bids keep their order, so nothing moves under the mouse.
func _write_deal(item: Dictionary) -> void:
	var stage: Dictionary = item["stage"]
	var kind: String = stage["stage"]
	var i_own: bool = item["owner"] == _data.me
	var owner_name := _data.you_or_name(item["owner"])
	paper.tab_color = Palette.STRIKE if kind != "open" else Palette.TRANSIT
	paper.tab_text = "Disputa" if kind != "open" else "Proposta"
	paper.tab_note = "Dono: %s" % owner_name
	for property: int in item["subject"]:
		paper.put(StreetPlate.create(property, _data, 66.0))
	if (item["subject"] as Array).size() == 1:
		paper.row("Cotação", GameClient.format_money(_data.quote(item["subject"][0])))
	for offer: Dictionary in item["offers"]:
		paper.dash()
		paper.put(Bid.create(offer, _data))
		if kind == "deciding" and i_own:
			paper.button("Fechar com %s" % _data.player_name(offer["buyer"]), orders.choose_offer.bind(item, offer), &"ActionButton", not _paused)
	if kind == "deciding" and not i_own:
		paper.dash()
		paper.write("%s escolhe com quem fechar." % owner_name, &"Small")
	if kind == "open" and int(stage["awaiting"]) == _data.me:
		paper.dash()
		paper.write("Aceitar abre 10 segundos para os outros cobrirem.", &"Small")
		paper.button("Aceitar", orders.accept_offer.bind(item), &"ActionButton", not _paused)
		paper.button("Contrapor", wants.emit.bind(&"counter", item), &"LineButton", not _paused)
		paper.button("Recusar", orders.close_offer.bind(item), &"LineButton", not _paused)


func _write_debt() -> void:
	var debt := _data.debt()
	var debtor := _data.turn()
	var creditor := _data.debt_creditor()
	var amount: int = debt["amount"]
	paper.tab_color = Palette.DEBT
	paper.tab_text = "Cobrança"
	paper.tab_note = "Vencida"
	paper.write("%s deve a %s" % [_data.you_or_name(debtor), _data.name_of(debt["creditor"])], &"Heading")
	paper.write(GameClient.format_money(amount), &"Title")
	paper.dash()
	var proposed: Variant = debt.get("proposed_installments")
	if debtor == _data.me:
		var missing := amount - _data.my_cash()
		paper.row("Na carteira", GameClient.format_money(_data.my_cash()))
		paper.row("Falta", GameClient.format_money(maxi(missing, 0)), true)
		paper.dash()
		paper.button("Vender ou trocar uma rua", wants.emit.bind(&"sale", MatchData.NOBODY))
		paper.button("Pedir ao banco ou a um amigo", wants.emit.bind(&"bank", null))
		if creditor != MatchData.NOBODY and debt.get("loan") == null:
			if proposed == null:
				for count: int in [3, 6]:
					paper.button("Propor %d parcelas sem juros" % count, orders.propose_installments.bind(count))
			else:
				paper.write("Você propôs %d parcelas. %s responde." % [int(proposed), _data.player_name(creditor)], &"Small")
	elif creditor == _data.me:
		if proposed != null:
			paper.write("%s propõe pagar em %d parcelas, sem juros." % [_data.player_name(debtor), int(proposed)])
		paper.button("Perdoar metade", orders.forgive_debt.bind(amount / 2))
		paper.button("Perdoar tudo", orders.forgive_debt.bind(amount))
		if debt.get("loan") != null:
			paper.button("Ficar com a garantia", orders.foreclose, &"GraveButton")
	else:
		paper.write("Um resgate ainda salva: compre uma rua de %s ou empreste." % _data.player_name(debtor))
		paper.button("Propor negócio", wants.emit.bind(&"trade", {"owner": debtor}))
		paper.button("Oferecer empréstimo", wants.emit.bind(&"bank", debtor))


func _write_attack(attack: Dictionary) -> void:
	var code: String = attack["code"]
	paper.tab_color = Palette.STRIKE
	paper.tab_text = "Sabotagem"
	paper.tab_note = "De %s" % _data.you_or_name(attack["by"])
	var stand := CenterContainer.new()
	stand.add_child(CardView.create(code))
	paper.put(stand)
	var target: Variant = attack.get("target_property")
	if target != null:
		paper.row("Alvo", _data.property_short(target), true)
	elif attack.get("target_player") != null:
		paper.row("Alvo", _data.you_or_name(attack["target_player"]), true)


func _offer_defense() -> void:
	var left: int = _data.view["attack"]["remaining_ms"]
	clock.start(left, maxi(left, 10_000), _paused, "Alguém defende?")
	for card: Dictionary in _data.my_cards():
		if card["code"] == "ta_no_papel":
			_set_actions("Usar Tá no papel", orders.use_defense.bind(int(card["id"])))
			return
	hint.text = "Quem tiver a carta Tá no papel pode anular."


# --- Action of the moment ---

func _offer_debt_actions() -> void:
	var debt := _data.debt()
	if _data.is_my_turn():
		var missing := int(debt["amount"]) - _data.my_cash()
		_set_actions("Pagar", orders.pay, "Declarar falência", _ask_bankruptcy)
		second_button.theme_type_variation = &"GraveButton"
		main_button.disabled = _paused or missing > 0
		second_button.disabled = _paused or missing <= 0
	elif _data.debt_creditor() == _data.me and debt.get("proposed_installments") != null:
		_set_actions("Aceitar parcelas", orders.answer_installments.bind(true), "Não aceito", orders.answer_installments.bind(false))
	else:
		hint.text = "%s precisa resolver uma dívida." % _data.player_name(_data.turn())


func _offer_turn_actions() -> void:
	if not _data.is_my_turn():
		hint.text = "Vez de %s. Dá para negociar enquanto isso." % _data.player_name(_data.turn())
		return
	if _paused:
		return
	var jailed := _data.is_jailed(_data.me)
	match _data.phase_kind():
		"awaiting_roll":
			if jailed:
				hint.text = "Dupla nos dados solta você. Qualquer um pode pagar a fiança."
				_set_actions("Tentar uma dupla", orders.roll, "Pagar fiança de %s" % GameClient.short_money(_data.view.get("bail", 0)), orders.pay_bail.bind(_data.me))
			else:
				_set_actions("Lançar dados", orders.roll)
			main_button.disabled = _data.has_open_window()
		"awaiting_purchase":
			var price := _data.quote(_data.phase()["property"])
			_set_actions("Comprar por %s" % GameClient.short_money(price), orders.buy, "Deixar com o banco", orders.decline)
			main_button.disabled = _data.my_cash() < price
			if main_button.disabled:
				hint.text = "Falta dinheiro para comprar."
			else:
				hint.text = "Preço exato: %s" % GameClient.format_money(price)
		"awaiting_end_turn":
			_set_actions("Encerrar turno", orders.end_turn)
		"awaiting_discard":
			hint.text = "Sua mão passou do limite."
			_set_actions("Escolher descarte", wants.emit.bind(&"hand", null))


func _set_actions(main_text := "", main := Callable(), second_text := "", second := Callable(), style: StringName = &"ActionButton") -> void:
	_main = main
	_second = second
	_main_text = main_text
	main_button.theme_type_variation = style
	second_button.theme_type_variation = &"QuietButton"
	for pair: Array in [[main_button, main_text, main], [second_button, second_text, second]]:
		var key := pair[0] as Button
		key.text = pair[1]
		key.visible = (pair[2] as Callable).is_valid()
		key.disabled = _paused


## Blocks repeated clicks and says so until the server answers. Dialogs open at once.
func _send(action: Callable, key: Button) -> void:
	if not action.is_valid() or is_quiet():
		return
	if action.get_object() == orders:
		for other: Button in [main_button, second_button]:
			other.disabled = true
		if key == main_button:
			main_button.text = "Aguardando confirmação"
	action.call()


func _ask_bankruptcy() -> void:
	wants.emit(&"bankruptcy", null)
