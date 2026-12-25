class_name HandDialog
extends RefCounted
## My cards. Only how many they are is public.

const SIDE := Vector2(860, 596)
## For the one card too many.
const WIDE := Vector2(1010, 596)


static func open(on: Node, data: MatchData, orders: Orders) -> void:
	var must_discard := data.is_my_turn() and data.phase_kind() == "awaiting_discard"
	var modal := Modal.open(on, "Descarte uma" if must_discard else "Suas cartas", &"cards", WIDE if data.my_cards().size() > 3 else SIDE, true)
	if data.my_cards().is_empty():
		CardBox.words(modal.body, "Mão vazia.", &"Title")
		CardBox.words(modal.body, "Cartas aparecem em Sorte ou Revés. As que dá para guardar vêm para cá, e só você vê.")
		return
	if must_discard:
		CardBox.words(modal.body, "Sua mão passou do limite. A carta escolhida volta para o baralho.", &"Strong").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line := modal.columns(26)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	for index: int in data.my_cards().size():
		var card: Dictionary = data.my_cards()[index]
		var tile := VBoxContainer.new()
		tile.add_theme_constant_override(&"separation", 14)
		tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var view := CardView.create(card["code"])
		tile.add_child(view)
		view.deal.call_deferred(Vector2(260, 120), index * 0.09)
		_answer(tile, data, orders, card, must_discard, modal)
		line.add_child(tile)


static func _answer(tile: VBoxContainer, data: MatchData, orders: Orders, card: Dictionary, must_discard: bool, modal: Modal) -> void:
	var id: int = card["id"]
	var code: String = card["code"]
	if must_discard:
		tile.add_child(_key("Descartar", "undo", modal.then(orders.discard.bind(id)), SolidKey.Tone.RED))
		return
	var mine_now := data.is_my_turn() and data.phase_kind() in ["awaiting_roll", "awaiting_end_turn"]
	if code == "ta_no_papel":
		tile.add_child(_key("Só como reação", "", Callable()))
		return
	if not Cards.needs_street(code):
		var key := _key("Usar", "check", modal.then(orders.play_card.bind(id, null, null)))
		key.disabled = not mine_now or (code == "habeas_corpus" and not data.is_jailed(data.me))
		tile.add_child(key)
		return
	var streets: Array = []
	for property: int in data.property_count():
		var holder := data.owner_of(property)
		var fits := holder == data.me if Cards.wants_own_street(code) else holder not in [data.me, MatchData.NOBODY]
		if fits and not data.is_company(property):
			streets.append([data.property_short(property) if holder == data.me else "%s, de %s" % [data.property_short(property), data.player_name(holder)], property])
	var target := Modal.choice(streets)
	target.custom_minimum_size.x = CardView.SIZE.x
	tile.add_child(target)
	var use := _key("Usar", "check", func() -> void:
		var property := target.get_selected_id()
		modal.close()
		orders.play_card(id, property, null))
	use.disabled = not mine_now or streets.is_empty()
	tile.add_child(use)


## Without an action it only says something.
static func _key(word: String, icon: String, action: Callable, tone := SolidKey.Tone.GOLD) -> SolidKey:
	var key := SolidKey.create(word, icon, action if action.is_valid() else func() -> void: pass, tone)
	key.custom_minimum_size = Vector2(CardView.SIZE.x, 50.0)
	key.disabled = not action.is_valid()
	return key
