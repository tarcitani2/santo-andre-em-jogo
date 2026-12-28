class_name Desk
extends Control
## What is mine to read and to press: one paper at a time on the right, the row of
## the moment under the board and the tools at its sides. The paper is
## chosen by what matters most right now, and its drawer opens only when it concerns me or the table.

## Something that needs a dialog: its name and what it is about.
signal wants(dialog: StringName, about: Variant)
signal last_seconds(second: int)

const QUIET_MS := 350
const MOMENT_TALL := 68.0
const TOOLS_TALL := 57.0
const FOOT := 13.0
## Of each tool at the sides of the row of the moment. The narrow ones have the drawing over the word.
const TOOL_LEAST := 60.0
const TOOL_MOST := 150.0
const TOOL_STACKED_UNDER := 132.0
const MOMENT_AIR := 10.0
## The tools only go there with this much width, and the row does not grow beyond the other.
const FLANK_LEAST := 1000.0
const FLANK_MOST := 1080.0
## What the board leaves below it: both rows, or only the row of the moment while the tools are at
## its sides.
const UNDER_ROWS := 148.0
const UNDER_ROW := 84.0
const PLACE_SECONDS := 0.3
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
var _main_icon := ""
## A key that has just changed its meaning does not listen yet, so nobody accepts a deal
## while trying to roll the dice.
var _quiet_until_ms := 0
var _window_length: Dictionary[int, int] = {}

@onready var tools: BoxContainer = %Tools
@onready var drawer: Drawer = %Drawer
@onready var paper: Dossier = %Sheet
@onready var moment: MomentBar = %Moment
@onready var clock := moment.clock
@onready var main_button := moment.main_key
@onready var second_button := moment.second_key

## Where the moment and the tools share the foot of the screen.
var _row := Rect2()
var _is_flanked := false
var _tools_gap := Control.new()
var _placing: Tween
var _turning: Tween
var _cards_key: ToolKey
var _inbox_key: ToolKey


func _ready() -> void:
	main_button.pressed.connect(func() -> void: _send(_main, main_button))
	second_button.pressed.connect(func() -> void: _send(_second, second_button))
	clock.last_seconds.connect(last_seconds.emit)
	moment.minimum_size_changed.connect(_make_room)
	tools.add_child(ToolKey.create("trade", "Negociar", wants.emit.bind(&"trade", {})))
	_inbox_key = ToolKey.create("doc", "Propostas", wants.emit.bind(&"inbox", null))
	tools.add_child(_inbox_key)
	# Two at each side: what is between them belongs to the moment.
	_tools_gap.size_flags_horizontal = SIZE_EXPAND_FILL
	_tools_gap.mouse_filter = MOUSE_FILTER_IGNORE
	_tools_gap.hide()
	tools.add_child(_tools_gap)
	_cards_key = ToolKey.create("cards", "Cartas", wants.emit.bind(&"hand", null))
	tools.add_child(_cards_key)
	tools.add_child(ToolKey.create("bank", "Banco", wants.emit.bind(&"bank", null)))


func start(data: MatchData) -> void:
	_data = data
	_selected = MatchData.NOBODY
	_window_length.clear()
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


## Space that the board should point at.
func focus_space() -> int:
	if _selected != MatchData.NOBODY:
		return _selected
	var hot := _data.hot_negotiation()
	if not hot.is_empty():
		return _data.space_of(hot["subject"][0])
	return _data.player(_data.turn()).get("position", 0)


## Why the paper should be on the screen now, or nothing. It follows the order of the papers.
func reason() -> String:
	if _data.view.get("attack") != null:
		return "attack"
	if _selected != MatchData.NOBODY:
		return "space %d" % _selected
	var hot := _data.hot_negotiation()
	if not hot.is_empty():
		return "deal %d %s" % [int(hot["id"]), hot["stage"]["stage"]]
	var asked := _offer_for_me()
	if not asked.is_empty():
		return "offer %d" % int(asked["id"])
	match _data.phase_kind():
		"awaiting_payment" when _data.me in [_data.turn(), _data.debt_creditor()]:
			return "debt %s" % _data.debt().get("proposed_installments")
		"awaiting_purchase" when _data.is_my_turn():
			return "buy %d" % int(_data.phase()["property"])
	return ""


## Puts the row of the moment under the board and the tools at its sides, two and two, or in a row of
## their own below it.
func arrange(board: Rect2, tools_flank: bool, glides: bool) -> void:
	var wide := minf(board.size.x, FLANK_MOST) if tools_flank else board.size.x
	_row = Rect2(board.get_center().x - wide / 2.0, size.y - (UNDER_ROW if tools_flank else UNDER_ROWS) + 4.0, wide, MOMENT_TALL)
	var is_change := tools_flank != _is_flanked
	_is_flanked = tools_flank
	if _turning != null:
		_turning.kill()
	if glides and is_change:
		# Nobody presses a tool that has just come under the mouse.
		tools.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
		_turning = create_tween()
		_turning.tween_property(tools, "modulate:a", 0.0, PLACE_SECONDS * 0.3)
		_turning.tween_callback(_place_tools)
		_turning.tween_property(tools, "modulate:a", 1.0, PLACE_SECONDS * 0.7)
		_turning.tween_callback(func() -> void: tools.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED)
	else:
		tools.modulate.a = 1.0
		tools.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
		_place_tools()
	_place_moment(glides)


func _place_moment(glides: bool) -> void:
	var place := _row
	if _is_flanked:
		place = _row.grow_individual(-_side_room(), 0.0, -_side_room(), 0.0)
	if _placing != null:
		_placing.kill()
	if glides:
		_placing = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_placing.tween_property(moment, "position", place.position, PLACE_SECONDS)
		_placing.tween_property(moment, "size", place.size, PLACE_SECONDS)
	else:
		moment.position = place.position
		moment.size = place.size


## Width of each tool at the sides. They give way when the row of the moment has a lot to say.
func _tool_wide() -> float:
	var apart := tools.get_theme_constant(&"separation")
	var left := _row.size.x - moment.get_combined_minimum_size().x - 2.0 * MOMENT_AIR - 4.0 * apart
	return clampf(floorf(left / 4.0), TOOL_LEAST, TOOL_MOST)


## What two tools take at each side of the row.
func _side_room() -> float:
	return 2.0 * (_tool_wide() + tools.get_theme_constant(&"separation")) + MOMENT_AIR


func _place_tools() -> void:
	var wide := _tool_wide()
	var is_stacked := wide < TOOL_STACKED_UNDER
	var letters := ToolKey.LETTERS
	for key: ToolKey in _tool_keys():
		letters = mini(letters, key.letters_in(wide, is_stacked))
	for key: ToolKey in _tool_keys():
		if _is_flanked:
			key.fit_in(wide, is_stacked, letters)
		else:
			key.fit_in(0.0, false)
	_tools_gap.visible = _is_flanked
	tools.position = Vector2(_row.position.x, _row.position.y + (MOMENT_TALL - TOOLS_TALL) / 2.0 if _is_flanked else size.y - FOOT - TOOLS_TALL)
	tools.size = Vector2(_row.size.x, TOOLS_TALL)


## The row of the moment said something longer or shorter: the tools make room, where they are.
func _make_room() -> void:
	if _is_flanked and _row.size.x > 0.0:
		_place_tools()
		_place_moment(false)


func _tool_keys() -> Array[ToolKey]:
	var keys: Array[ToolKey] = []
	for child: Node in tools.get_children():
		if child is ToolKey:
			keys.append(child)
	return keys


func refresh(data: MatchData, paused: bool) -> void:
	_data = data
	_paused = paused
	_cards_key.badge = data.my_cards().size()
	_inbox_key.badge = waiting_for_me().size()
	clock.hide()
	moment.hint("")
	var before := [main_button.word, second_button.word]
	_choose_paper()
	_choose_actions()
	if _data.is_my_turn() and not _data.skip_vote().is_empty():
		if _data.phase_kind() == "awaiting_payment":
			moment.hint("Você está demorando na dívida. Se a maioria votar, terá que vender propriedades ou falir.")
		else:
			moment.hint("Você está demorando. Se a maioria concordar, a mesa pula a sua vez.")
	if [main_button.word, second_button.word] != before:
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
		paper.button("Voltar", "back", inspect.bind(_selected))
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


## The two keys of the bar. An offer never takes the place of one's own turn: it is
## answered on the paper itself.
func _choose_actions() -> void:
	_set_actions()
	var hot := _data.hot_negotiation()
	var i_own: bool = not hot.is_empty() and hot["owner"] == _data.me
	if _data.is_bankrupt(_data.me):
		moment.hint("Você faliu. Dá para ficar e assistir.")
	elif _data.view.get("attack") != null:
		_offer_defense()
	elif not hot.is_empty() and hot["stage"]["stage"] == "window":
		var left: int = hot["stage"]["remaining_ms"]
		_window_length[hot["id"]] = maxi(_window_length.get(hot["id"], 0), left)
		clock.start(left, _window_length[hot["id"]], _paused, "Alguém paga mais?")
		if i_own:
			moment.hint("Você pré-aceitou. Espere o relógio: quem cobrir entra na sua escolha.")
		else:
			_set_actions("Eu cubro!", "megaphone", wants.emit.bind(&"cover", hot))
			main_button.tone = SolidKey.Tone.RED
	elif i_own:
		moment.hint("O tempo acabou. A escolha é sua, e não precisa ser a maior.")
		_set_actions("", "", Callable(), "Não vender", "key", orders.keep_property.bind(hot))
	elif _data.phase_kind() == "awaiting_payment":
		_offer_debt_actions()
	else:
		_offer_turn_actions()
	if _data.missing_player() != MatchData.NOBODY and _data.is_host():
		_offer_to_go_on(_data.missing_player())


## Only the host may end the wait. The others see for whom it is.
func _offer_to_go_on(missing: int) -> void:
	clock.hide()
	_set_actions("Seguir sem esperar", "right", orders.go_on, "Expulsar", "exit", wants.emit.bind(&"kick", missing))
	for key: SolidKey in [main_button, second_button]:
		key.disabled = false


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
	moment.set_key(main_button, _main_text, _main_icon, main_button.tone)
	for key: SolidKey in [main_button, second_button]:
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
	paper.tab_note = BoardFace.SPECIAL_NAMES[kind]
	paper.tab_color = Palette.STRIKE
	paper.put(Emblem.create(kind, BoardFace.SPECIAL_COLORS[kind], 158.0))
	paper.write(SPACE_NOTES.get(kind, ""))
	if kind == "start":
		paper.note("Bônus", "Receba %s" % GameClient.format_money(_data.salary), "refund")
	elif item.has("amount"):
		paper.note("Imposto" if kind == "tax" else "Restituição", "%s %s" % ["Pague" if kind == "tax" else "Receba", GameClient.format_money(item["amount"])], "refund")
	if kind == "jail":
		for player: Dictionary in _data.view["players"]:
			if player.get("jailed") != null:
				paper.row("%s na prisão" % _data.player_name(player["id"]), "%d turnos" % int(player["jailed"]))


func _write_deed(property: int) -> void:
	var title := _data.title(property)
	var holder := _data.owner_of(property)
	var is_street := not _data.is_company(property)
	paper.tab_text = "Casa %02d" % (_data.space_of(property) + 1)
	paper.tab_note = "À venda" if holder == MatchData.NOBODY else _data.you_or_name(holder)
	paper.tab_color = Palette.CLOCK if holder == MatchData.NOBODY else _data.player_color(holder)
	var card := PlaceCard.create(property, _data)
	paper.put(card)
	paper.spare(card.picture)
	paper.write(_data.deed(property).get("note", ""), &"Small")
	if holder == MatchData.NOBODY:
		paper.note("Cotação", GameClient.format_money(title["quote"]), "refund")
	else:
		paper.row("Cotação", GameClient.format_money(title["quote"]))
	if is_street:
		paper.row("Aluguel por visita", GameClient.format_money(title["rent"]))
	else:
		paper.row("Tarifa por ponto", GameClient.format_money(title["rent"]))
	var building: Variant = title.get("building")
	if building != null:
		paper.put(FactRow.holding("Obra %s" % KIND_NAMES[building["kind"]].to_lower(), LevelDots.create(int(building["level"]), 3)))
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
	var may_manage := _data.may_manage() and not _paused
	if holder == MatchData.NOBODY:
		return
	if holder != _data.me:
		for sale: Dictionary in _data.sales():
			if property in sale["terms"]["receives"]["properties"]:
				paper.remark("Anunciada por %s." % ", ".join(_data.describe_side(sale["terms"]["gives"], sale.get("shown", {}))))
				paper.button("Aceitar o anúncio", "check", orders.accept_sale.bind(int(sale["id"])), SolidKey.Tone.GOLD, not _paused)
		paper.button("Propor negócio", "trade", wants.emit.bind(&"trade", {"owner": holder, "property": property}), SolidKey.Tone.PAPER, not _paused)
		return
	if not (title.get("build_options", []) as Array).is_empty():
		paper.button("Construir", "crane", wants.emit.bind(&"works", property), SolidKey.Tone.PAPER, may_manage)
	elif not _data.is_company(property) and _data.level(property) < WorksDialog.MOST:
		paper.remark("Para construir, pare aqui de novo. Só uma obra por vez de jogar.")
	# One signature covers every street of the same neighbour, so each one is asked once.
	var asked: Array[int] = []
	for neighbor: int in title.get("missing_permits", []):
		var signer := _data.owner_of(neighbor)
		if signer in asked:
			continue
		asked.append(signer)
		if _is_waiting_for(signer, property):
			paper.remark("Licença pedida. %s ainda não respondeu." % _data.player_name(signer))
			continue
		paper.button("Pedir licença a %s" % _data.player_name(_data.owner_of(neighbor)), "doc", wants.emit.bind(&"permit", {"property": property, "neighbor": neighbor}))
	if title.get("sell_value") != null:
		paper.button("Vender um nível por %s" % GameClient.short_money(title["sell_value"]), "rate_down", orders.sell_building.bind(property), SolidKey.Tone.PAPER, _data.is_my_turn() and not _paused)
	paper.button("Anunciar venda", "megaphone", wants.emit.bind(&"sale", property), SolidKey.Tone.PAPER, not _paused)
	if _data.bank_price(property) != MatchData.NO_PRICE:
		var may_sell := _data.is_my_turn() and not _data.is_jailed(_data.me) and not _paused
		paper.button("Vender ao banco por %s" % GameClient.short_money(_data.bank_price(property)), "bank", wants.emit.bind(&"bank_sale", property), SolidKey.Tone.PAPER, may_sell)


## Whether that neighbour already has a request of mine about this street.
func _is_waiting_for(signer: int, property: int) -> bool:
	for request: Dictionary in _data.view.get("permit_requests", []):
		if int(request["property"]) == property and _data.owner_of(int(request["neighbor"])) == signer:
			return true
	return false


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
		var bid := Bid.create_for(offer, _data)
		if kind == "deciding" and i_own:
			bid.body.add_child(paper.key("Fechar com %s" % _data.player_name(offer["buyer"]), "check", orders.choose_offer.bind(item, offer), SolidKey.Tone.GOLD, not _paused))
		paper.put(bid)
	if kind == "deciding" and not i_own:
		paper.write("%s escolhe com quem fechar." % owner_name, &"Small")
	if kind == "open" and int(stage["awaiting"]) == _data.me:
		paper.remark("Aceitar abre 20 segundos para os outros cobrirem.")
		paper.button("Aceitar", "check", orders.accept_offer.bind(item), SolidKey.Tone.GOLD, not _paused)
		paper.button("Contrapor", "sync", wants.emit.bind(&"counter", item), SolidKey.Tone.PAPER, not _paused)
		paper.button("Recusar", "back", orders.close_offer.bind(item), SolidKey.Tone.PAPER, not _paused)


func _write_debt() -> void:
	var debt := _data.debt()
	var debtor := _data.turn()
	var creditor := _data.debt_creditor()
	var amount: int = debt["amount"]
	paper.tab_color = Palette.DEBT
	paper.tab_text = "Cobrança"
	paper.tab_note = "Vencida"
	paper.put(DebtLine.create(debtor, creditor, _data))
	var total := paper.write(GameClient.format_money(amount), &"Title")
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	total.add_theme_color_override(&"font_color", Palette.DEBT)
	var proposed: Variant = debt.get("proposed_installments")
	if debtor == _data.me:
		paper.row("Na carteira", GameClient.format_money(_data.my_cash()))
		paper.note("Falta", GameClient.format_money(maxi(amount - _data.my_cash(), 0)), "refund")
		paper.button("Vender ou trocar uma rua", "trade", wants.emit.bind(&"sale", MatchData.NOBODY))
		paper.button("Vender ao banco pela metade", "rate_down", wants.emit.bind(&"bank_sale", null), SolidKey.Tone.PAPER, not _data.is_jailed(_data.me))
		paper.button("Pedir empréstimo", "bank", wants.emit.bind(&"bank", null))
		if creditor != MatchData.NOBODY and debt.get("loan") == null:
			if proposed == null:
				for count: int in [_data.longest_term() / 2, _data.longest_term()]:
					paper.button("Propor %d parcelas sem juros" % count, "history", orders.propose_installments.bind(count))
			else:
				paper.write("Você propôs %d parcelas. %s responde." % [int(proposed), _data.player_name(creditor)], &"Small")
	elif creditor == _data.me:
		if proposed != null:
			paper.write("%s propõe pagar em %d parcelas, sem juros." % [_data.player_name(debtor), int(proposed)])
		paper.button("Perdoar metade", "gift", orders.forgive_debt.bind(amount / 2))
		paper.button("Perdoar tudo", "gift", orders.forgive_debt.bind(amount))
		if debt.get("loan") != null:
			paper.button("Ficar com a garantia", "key", orders.foreclose, SolidKey.Tone.RED)
	else:
		paper.write("Um resgate ainda salva: compre uma rua de %s ou empreste." % _data.player_name(debtor))
		paper.button("Propor negócio", "trade", wants.emit.bind(&"trade", {"owner": debtor}))
		paper.button("Oferecer empréstimo", "bank", wants.emit.bind(&"bank", debtor))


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
		paper.row("Alvo", _data.property_short(target))
	elif attack.get("target_player") != null:
		paper.row("Alvo", _data.you_or_name(attack["target_player"]))


func _offer_defense() -> void:
	var left: int = _data.view["attack"]["remaining_ms"]
	clock.start(left, maxi(left, 10_000), _paused, "Alguém defende?")
	var chosen: Dictionary = {}
	for card: Dictionary in _data.my_cards():
		if card["code"] == "chumbo_trocado":
			chosen = card
			break
		if card["code"] == "ta_no_papel" and chosen.is_empty():
			chosen = card
	if not chosen.is_empty():
		var label := "Usar Chumbo trocado" if chosen["code"] == "chumbo_trocado" else "Usar Tá no papel"
		_set_actions(label, "shield", orders.use_defense.bind(int(chosen["id"])))
		return
	moment.hint("Quem tiver Tá no papel ou Chumbo trocado pode anular.")


# --- Action of the moment ---

func _offer_debt_actions() -> void:
	if _data.is_debt_forced():
		clock.start(_data.debt_deadline_ms(), ForcedDebtDialog.TOTAL_MS, _paused, "Resolver dívida")
		if _data.is_my_turn():
			moment.hint("Venda propriedades para pagar ou declare falência.")
		else:
			moment.hint("%s precisa vender propriedades ou declarar falência." % _data.player_name(_data.turn()))
		return
	var debt := _data.debt()
	if _data.is_my_turn():
		var missing := int(debt["amount"]) - _data.my_cash()
		_set_actions("Pagar", "bank", orders.pay, "Declarar falência", "strike", _ask_bankruptcy)
		second_button.tone = SolidKey.Tone.RED
		main_button.disabled = _paused or missing > 0
		second_button.disabled = _paused or missing <= 0
	elif _data.debt_creditor() == _data.me and debt.get("proposed_installments") != null:
		_set_actions("Aceitar parcelas", "check", orders.answer_installments.bind(true), "Não aceito", "back", orders.answer_installments.bind(false))
	elif not _offer_skip():
		moment.hint("%s precisa resolver uma dívida." % _data.player_name(_data.turn()))


func _offer_turn_actions() -> void:
	if not _data.is_my_turn():
		if _offer_skip():
			return
		moment.hint("Vez de %s. Dá para negociar enquanto isso." % _data.player_name(_data.turn()))
		return
	if _paused:
		return
	var jailed := _data.is_jailed(_data.me)
	match _data.phase_kind():
		"awaiting_roll":
			if jailed:
				moment.hint("Tire uma dupla ou pague a fiança. Os outros também podem pagar.")
				_set_actions("Tentar uma dupla", "dice", orders.roll, "Fiança de %s" % GameClient.short_money(_data.view.get("bail", 0)), "key", orders.pay_bail.bind(_data.me))
			else:
				_set_actions("Lançar dados", "dice", orders.roll)
			main_button.disabled = _data.has_open_window()
		"awaiting_fare":
			var toll := int(_data.phase()["property"])
			moment.hint("Você está na %s. Cada ponto dos dados custa %s." % [_data.property_short(toll), GameClient.short_money(_data.rent(toll))])
			_set_actions("Jogar pela tarifa", "dice", orders.roll)
			main_button.disabled = _data.has_open_window()
		"awaiting_purchase":
			var price := _data.quote(_data.phase()["property"])
			_set_actions("Comprar por %s" % GameClient.short_money(price), "home", orders.buy, "Deixar com o banco", "bank", orders.decline)
			main_button.disabled = _data.my_cash() < price
			if main_button.disabled:
				moment.hint("Falta dinheiro para comprar.")
			else:
				moment.hint("Preço exato:\n%s" % GameClient.format_money(price))
		"awaiting_end_turn":
			var street := _data.street_to_build()
			if street == MatchData.NOBODY:
				_set_actions("Encerrar turno", "check", orders.end_turn)
			else:
				_set_actions("Encerrar turno", "check", orders.end_turn, "Construir", "crane", wants.emit.bind(&"works", street))
		"awaiting_discard":
			moment.hint("Sua mão passou do limite.")
			_set_actions("Escolher descarte", "cards", wants.emit.bind(&"hand", null))


## Somebody has been thinking for minutes and the others may move on. Returns whether they may.
func _offer_skip() -> bool:
	var vote := _data.skip_vote()
	if vote.is_empty() or _paused or _data.is_bankrupt(_data.me):
		return false
	var voted: Array = vote["voted"]
	if _data.phase_kind() == "awaiting_payment":
		moment.hint("%s está demorando na dívida. Para cobrar agora: %d de %d votos." % [_data.player_name(int(vote["player"])), voted.size(), int(vote["needed"])])
	else:
		moment.hint("%s está demorando. Para pular a vez: %d de %d votos." % [_data.player_name(int(vote["player"])), voted.size(), int(vote["needed"])])
	if voted.any(func(id: Variant) -> bool: return int(id) == _data.me):
		_set_actions("", "", Callable(), "Deixa pensar", "back", orders.vote_skip.bind(false))
	else:
		_set_actions("Pular a vez", "right", orders.vote_skip.bind(true))
		main_button.tone = SolidKey.Tone.RED
	return true


func _set_actions(main_text := "", main_icon := "", main := Callable(), second_text := "", second_icon := "", second := Callable()) -> void:
	_main = main
	_second = second
	_main_text = main_text
	_main_icon = main_icon
	moment.set_key(main_button, main_text, main_icon)
	moment.set_key(second_button, second_text, second_icon, SolidKey.Tone.PAPER)
	for key: SolidKey in [main_button, second_button]:
		key.disabled = _paused
	# Gold means "your move". The tools give it up while there is one.
	for tool: ToolKey in _tool_keys():
		tool.is_lit = main_text.is_empty() and second_text.is_empty()


## Blocks repeated clicks and says so until the server answers. Dialogs open at once.
func _send(action: Callable, key: SolidKey) -> void:
	if not action.is_valid() or is_quiet():
		return
	if action.get_object() == orders:
		for other: SolidKey in [main_button, second_button]:
			other.disabled = true
		if key == main_button:
			moment.set_key(main_button, "Aguardando", "sync", main_button.tone)
	action.call()


func _ask_bankruptcy() -> void:
	wants.emit(&"bankruptcy", null)
