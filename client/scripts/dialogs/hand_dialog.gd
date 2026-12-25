class_name HandDialog
extends RefCounted
## My cards. Only how many they are is public.

const SIDE := Vector2(900, 640)
## For the one card too many.
const WIDE := Vector2(1080, 640)
const TILE := 226.0


static func open(on: Node, data: MatchData, orders: Orders) -> void:
	var must_discard := data.is_my_turn() and data.phase_kind() == "awaiting_discard"
	var modal := Modal.open(on, "Descarte uma" if must_discard else "Suas cartas", &"cards", WIDE if data.my_cards().size() > 3 else SIDE, true)
	if data.my_cards().is_empty():
		CardBox.words(modal.body, "Mão vazia.", &"Title")
		CardBox.words(modal.body, "Cartas aparecem em Sorte ou Revés. As que dá para guardar vêm para cá, e só você vê.")
		return
	if must_discard:
		CardBox.words(modal.body, "Sua mão passou do limite. A carta escolhida volta para o baralho.", &"Strong").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line := modal.columns(18)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	for index: int in data.my_cards().size():
		var card: Dictionary = data.my_cards()[index]
		var tile := VBoxContainer.new()
		tile.add_theme_constant_override(&"separation", 9)
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size.x = TILE
		var stand := CenterContainer.new()
		var view := CardView.create(card["code"])
		stand.add_child(view)
		tile.add_child(stand)
		_explain(tile, card["code"])
		view.deal.call_deferred(Vector2(260, 120), index * 0.09)
		_answer(tile, data, orders, card, must_discard, modal)
		line.add_child(tile)


## When and on whom, under the card.
static func _explain(tile: VBoxContainer, code: String) -> void:
	var sheet := CardBox.create(8.0)
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.body.add_theme_constant_override(&"separation", 3)
	for item: Array in Cards.usage(code):
		sheet.body.add_child(Tag.create(item[0]))
		sheet.write(item[1], &"Small")
	tile.add_child(sheet)


## The key says by itself why the card cannot be used now.
static func _answer(tile: VBoxContainer, data: MatchData, orders: Orders, card: Dictionary, must_discard: bool, modal: Modal) -> void:
	var id: int = card["id"]
	var code: String = card["code"]
	if must_discard:
		tile.add_child(_key("Descartar", "undo", modal.then(orders.discard.bind(id)), SolidKey.Tone.RED))
		return
	if Cards.is_defense_reaction(code):
		tile.add_child(_key("Só como reação", "", Callable()))
		return
	var choose := modal.then(TargetDialog.open.bind(modal.get_parent(), data, orders, card))
	var needs_player := Cards.needs_player(code)
	var no_player: bool = needs_player and not data.view["players"].any(func(player: Dictionary) -> bool: return Cards.fits_player(code, int(player["id"]), data))
	if no_player:
		var reason := "Ninguém está preso" if code == "habeas_corpus" else ("Ninguém tem cartas" if code == "mao_boba" else "Nenhum alvo livre")
		tile.add_child(_key(reason, "", Callable()))
	elif Cards.wants_free_street(code) and data.is_jailed(data.me):
		tile.add_child(_key("Preso não viaja", "", Callable()))
	elif Cards.needs_street(code) and not range(data.property_count()).any(func(property: int) -> bool: return Cards.fits(code, property, data)):
		tile.add_child(_key("Nenhuma rua livre" if Cards.wants_free_street(code) else "Nenhuma rua serve", "", Callable()))
	elif not data.is_my_turn():
		tile.add_child(_key("Espere a sua vez", "", Callable()))
	elif data.phase_kind() not in ["awaiting_roll", "awaiting_end_turn"]:
		tile.add_child(_key("Resolva a jogada antes", "", Callable()))
	elif needs_player or Cards.needs_street(code):
		tile.add_child(_key("Escolher em quem", "play", choose))
	else:
		tile.add_child(_key("Usar agora", "check", modal.then(orders.play_card.bind(id, null, null))))


## Without an action it only says something.
static func _key(word: String, icon: String, action: Callable, tone := SolidKey.Tone.GOLD) -> SolidKey:
	var key := SolidKey.create(word, icon, action if action.is_valid() else func() -> void: pass, tone)
	key.custom_minimum_size = Vector2(TILE, 50.0)
	key.disabled = not action.is_valid()
	return key
