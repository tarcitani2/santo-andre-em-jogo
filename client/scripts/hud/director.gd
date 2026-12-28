class_name Director
extends Node
## Turns public events into camera, faces, sounds and one line of news. It never decides a
## result and never makes the table wait: what is on the papers is always the last state.
##
## One strong scene at a time. Whatever is late or repeated becomes just a line.

const RAW_EVERY_MS := 45_000
## Between the end of a walk and the card that it brings.
const CARD_PAUSE := 0.15
const SOUNDS: Dictionary[String, StringName] = {
	"property_bought": &"cash", "fare_rolled": &"stamp", "obligation_paid": &"cash", "refund_paid": &"cash", "salary_paid": &"cash", "property_sold_to_bank": &"cash", "offer_published": &"poster",
	"sale_published": &"poster", "offer_countered": &"poster", "rival_offer": &"poster", "window_opened": &"whistle", "deal_closed": &"stamp",
	"negotiation_closed": &"refused", "player_bankrupt": &"bankrupt", "match_finished": &"victory", "building_raised": &"stamp",
	"attack_opened": &"whistle", "attack_blocked": &"stamp", "attack_landed": &"refused", "sent_to_jail": &"cell", "released_from_jail": &"cash",
	"city_event": &"siren", "loan_signed": &"stamp", "loan_paid_ahead": &"stamp", "foreclosed": &"refused", "card_drawn": &"card", "debt_forced": &"whistle",
}


## Who stars in an event, what happened to them and how loud it is.
class Beat:
	var player: int
	var occasion: StringName
	var big: bool
	var title: String

	func _init(player_: int, occasion_: StringName, big_: bool, title_: String) -> void:
		player = player_
		occasion = occasion_
		big = big_
		title = title_


## Who had a scene, and of which kind.
signal starred(player: int, occasion: StringName)

var table: Table
var impact: Impact
var news: News
var dice: DiceView
var card_layer: CardReveal
var fare: FareScene

var _data: MatchData
## Who received each offer seen so far, because closing events do not repeat it.
var _owners: Dictionary[int, int] = {}
var _last_buyers: Dictionary[int, int] = {}
var _last_raw_ms := -RAW_EVERY_MS
var _session := 0
## My cards in the last state, to know which one has just arrived.
var _hand: Array[int] = []
## The scene of the fare already showed who paid and who got the money.
var _is_fare_told := false


func start(data: MatchData) -> void:
	_session += 1
	_data = data
	_owners.clear()
	_last_buyers.clear()
	impact.clear()
	card_layer.clear()
	fare.clear()
	_is_fare_told = false
	if not card_layer.closed.is_connected(impact.release):
		card_layer.closed.connect(impact.release)
	remember(data)


## Call it with every new state, before the events that came with the next one.
func remember(data: MatchData) -> void:
	_data = data
	_hand.assign(data.my_cards().map(func(card: Dictionary) -> int: return int(card["id"])))
	for item: Dictionary in data.negotiations():
		_owners[item["id"]] = item["owner"]
		_last_buyers[item["id"]] = item["offers"][-1]["buyer"]


func perform(events: Array, data: MatchData) -> void:
	var kept: Variant = _new_card(data)
	_data = data
	var delay := 0.0
	var has_card := false
	for index: int in events.size():
		var event: Dictionary = events[index]
		match String(event["event"]):
			"dice_rolled":
				var faces: Array = event["dice"]
				dice.roll(faces[0], faces[1])
				Sounds.play(&"dice")
				delay = _walk(event, false)
				_tell(event, delay)
			"fare_rolled":
				if events.slice(index + 1).any(func(it: Dictionary) -> bool: return it["event"] == "rent_covered"):
					# The bank pays it, so nobody cries.
					dice.roll(event["dice"][0], event["dice"][1])
					Sounds.play(&"dice")
					_tell(event, DiceView.TUMBLE_SECONDS)
					delay = DiceView.TUMBLE_SECONDS
				else:
					_show_fare(event, events.slice(index + 1))
					return
			"card_drawn":
				# The table learns that there is one more card. Only its owner sees which.
				var code: Variant = event.get("code") if event.get("code") != null else (kept if int(event["player"]) == data.me else null)
				_tell(event, delay)
				if code != null:
					has_card = has_card or event.get("code") != null
					_show_drawn(code, event, _price(events, index), _is_draw_cost(events, index, code, int(event["player"])), delay)
			"gift_opened":
				var seconds := table.seconds_until_passing(int(event["space"]))
				table.gifts.expect(int(event["space"]))
				_open_box(event, seconds)
				_tell(event, maxf(delay, table.seconds_until_arrival()))
			"player_moved" when has_card:
				# First everybody reads the card, and then it does what it says.
				table.hold(int(event["player"]))
				_go_on(events.slice(index), delay + CARD_PAUSE)
				return
			"player_moved":
				delay = _walk(event, true)
				_tell(event, delay)
			_:
				_tell(event, maxf(delay, table.seconds_until_arrival()))


## Two faces, the dice between them and what they cost. The rest waits for the end of it.
func _show_fare(event: Dictionary, rest: Array) -> void:
	impact.clear()
	card_layer.clear()
	dice.dismiss()
	impact.wait(FareScene.SECONDS)
	_is_fare_told = true
	fare.play(event, _data)
	_tell(event, FareScene.TOTAL_AT)
	var session := _session
	while session == _session and is_inside_tree() and fare.is_busy():
		await get_tree().process_frame
	if session == _session and is_inside_tree():
		impact.release()
		perform(rest, _data)


## The box bursts when the pawn goes over it. What was inside is told when the walk is over.
func _open_box(event: Dictionary, seconds: float) -> void:
	var session := _session
	if seconds > 0.0:
		await get_tree().create_timer(seconds).timeout
	if session != _session or not is_inside_tree():
		return
	Sounds.play(&"gift")
	table.gifts.open(int(event["space"]))


## The card that is in my hand now and was not before, or nothing.
func _new_card(data: MatchData) -> Variant:
	for card: Dictionary in data.my_cards():
		if int(card["id"]) not in _hand:
			return card["code"]
	return null


## The only neighbourhood that feels an event of the city, when it is not all of them.
func _place_of(event: Dictionary) -> String:
	return "" if event.get("neighborhood") == null else "Só em %s" % _data.neighborhood(event["neighborhood"])["name"]


## What the card drawn at `index` costs or gives, or nothing.
func _price(events: Array, index: int) -> int:
	for event: Dictionary in events.slice(index + 1):
		if event["event"] == "card_effect" and event["code"] == events[index].get("code") and event.get("amount") != null:
			return int(event["amount"])
	return 0


func _is_draw_cost(events: Array, index: int, code: String, who: int) -> bool:
	if code in Cards.BETS:
		for event: Dictionary in events.slice(index + 1):
			if event["event"] in ["obligation_paid", "obligation_pending"] and int(event.get("player", -1)) == who:
				return true
		return false
	return Cards.costs(code)


func _show_drawn(code: String, event: Dictionary, price: int, is_cost: bool, delay: float) -> void:
	var session := _session
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if session != _session or not is_inside_tree():
		return
	var who := int(event["player"])
	var is_private: bool = event.get("code") == null
	var verdict := ""
	if price > 0:
		verdict = "%s %s" % ["Paga" if is_cost else "Recebe", GameClient.short_money(price)]
	var headline := "Você guardou uma carta. Só você vê!" if is_private else "%s tirou Sorte ou Revés!" % _data.player_name(who)
	show_card(CardReveal.Notice.new(code, headline, _data.character(who), verdict, is_private, is_cost))


## The rest of what happened, once the card has been read.
func _go_on(events: Array, delay: float) -> void:
	var session := _session
	await get_tree().create_timer(delay).timeout
	while session == _session and is_inside_tree() and card_layer.is_busy():
		await get_tree().process_frame
	if session == _session and is_inside_tree():
		perform(events, _data)


## Sound, face and line of one event, after the walk that caused it.
func _tell(event: Dictionary, delay: float) -> void:
	var session := _session
	var line := EventText.describe(event, _data)
	var beats := _beats(event)
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	# The match may be another one by now.
	if session != _session or not is_inside_tree():
		return
	var kind: String = event["event"]
	news.tell(line, kind)
	if SOUNDS.has(kind) and not (SOUNDS[kind] == &"cash" and delay <= 0.0 and _involves_my_cash(event)):
		Sounds.play(SOUNDS[kind])
	if kind in ["player_bankrupt", "match_finished"]:
		impact.clear()
	if kind == "city_event":
		show_card(CardReveal.Notice.new(event["code"], "Evento da cidade!", -1, _place_of(event)))
	elif kind == "gift_opened":
		var who := int(event["player"])
		var inside: Dictionary = event["gift"]
		var verdict := ""
		if inside.has("amount"):
			verdict = "%s %s" % ["Paga" if inside["type"] == "coal" else "Recebe", GameClient.short_money(inside["amount"])]
		elif inside.has("property"):
			verdict = _data.property_short(inside["property"])
		show_card(CardReveal.Notice.new("gift_" + String(inside["type"]), "%s abriu um presente!" % _data.player_name(who), _data.character(who), verdict, false, inside["type"] == "coal"))
	elif kind == "card_effect" and Cards.face(event["code"]).family in [Cards.Family.BOOST, Cards.Family.DEFENSE]:
		var actor := int(event["player"])
		show_card(CardReveal.Notice.new(event["code"], "%s usou uma carta!" % _data.player_name(actor), _data.character(actor)))
	for beat: Beat in beats:
		play(beat, str(event).hash())


## True when the event directly changes the local player's cash right now.
func _involves_my_cash(event: Dictionary) -> bool:
	var kind: String = event["event"]
	if kind in ["property_bought", "salary_paid", "refund_paid", "released_from_jail"]:
		return int(event.get("player", -1)) == _data.me
	if kind == "obligation_paid":
		if int(event.get("player", -1)) == _data.me:
			return true
		return event.get("creditor") != null and int(event["creditor"]) == _data.me
	return false


func _beats(event: Dictionary) -> Array[Beat]:
	var beats: Array[Beat] = []
	var add := func(who: Variant, occasion: StringName, big: bool, title: String) -> void:
		if who != null and int(who) != MatchData.NOBODY:
			beats.append(Beat.new(int(who), occasion, big, "%s %s" % [_data.player_name(int(who)), title]))
	match String(event["event"]):
		"rival_offer":
			var id: int = event["negotiation"]
			var displaced: int = _last_buyers.get(id, MatchData.NOBODY)
			# Whoever lost the lead sees their own face, small: the clock is running and nothing may be
			# over the key that answers. The others see who dared, then the loser.
			if displaced != _data.me:
				add.call(event["buyer"], &"covers", true, "cobriu a oferta")
			if displaced != event["buyer"]:
				add.call(displaced, &"outbid", false, "perdeu a dianteira")
			_last_buyers[id] = event["buyer"]
		"deal_closed":
			add.call(event["buyer"], &"buys", true, "fechou negócio")
			add.call(event["owner"], &"sells", false, "vendeu")
		"negotiation_closed":
			var owner: int = _owners.get(event["negotiation"], MatchData.NOBODY)
			if event["reason"] in ["refused", "owner_kept"]:
				add.call(owner, &"refuses", event["reason"] == "owner_kept", "não vende")
				if event["reason"] == "refused":
					add.call(_last_buyers.get(event["negotiation"], MatchData.NOBODY), &"was_refused", false, "levou um não")
		"property_bought":
			add.call(event["player"], &"buys", false, "comprou do banco")
		"gift_opened":
			if event["gift"]["type"] == "street":
				add.call(event["player"], &"wins", true, "ganhou uma rua")
			elif event["gift"]["type"] == "coal":
				add.call(event["player"], &"was_refused", false, "ganhou carvão")
		"deal_owed":
			add.call(event["player"], &"in_debt", true, "ofereceu e não tinha")
		"obligation_paid":
			var creditor: Variant = event["creditor"]
			if _is_fare_told and creditor != null:
				_is_fare_told = false
				return beats
			if creditor == null and _is_tax(event):
				add.call(event["player"], &"pays_tax", true, "caiu no imposto")
			elif creditor != null and int(creditor) == _data.me:
				add.call(creditor, &"gets_rent", false, "recebeu aluguel")
			else:
				add.call(event["player"], &"pays_rent", false, "pagou" if creditor == null else "pagou aluguel")
		"obligation_pending":
			if event["creditor"] == null and _is_tax(event):
				add.call(event["player"], &"pays_tax", true, "não tem nem para o imposto")
			else:
				add.call(event["player"], &"in_debt", true, "não tem como pagar")
		"debt_forgiven":
			add.call(event["debtor"], &"rescued", false, "respirou")
		"attack_opened":
			add.call(event["by"], &"attacks", true, "jogou sabotagem")
		"attack_blocked":
			add.call(event["by"], &"defends", true, "anulou tudo")
		"attack_landed":
			# Whoever was arrested had this scene when the card was played.
			if event["code"] != "denuncia_anonima":
				add.call(event.get("target_player"), &"attacked", true, "foi atingido em cheio")
		"sent_to_jail":
			add.call(event["player"], &"jailed", true, "vai para a prisão")
		"released_from_jail":
			add.call(event["player"], &"freed", false, "está na rua")
		"building_raised":
			add.call(event["player"], &"builds", false, "ergueu uma obra")
		"foreclosed":
			add.call(event["debtor"], &"foreclosed", true, "perdeu a garantia")
		"debt_forced":
			add.call(event["player"], &"in_debt", true, "teve a dívida cobrada")
		"player_bankrupt":
			add.call(event["player"], &"bankrupt", true, "faliu")
	return beats


## True when the bank charges what the space under that person says.
func _is_tax(event: Dictionary) -> bool:
	var space: Dictionary = _data.spaces()[int(_data.player(int(event["player"])).get("position", 0))]
	return space["kind"] == "tax" and int(space["amount"]) == int(event["amount"])


## `strength` is one of Lines, or below zero to choose it here.
func play(beat: Beat, salt: int, strength := -1) -> void:
	var person := _data.person(beat.player)
	var cue := Impact.Cue.new()
	cue.scene = Acting.scene(beat.occasion, person, _strength(beat) if strength < 0 else strength, salt)
	cue.title = beat.title
	cue.big = beat.big
	table.cheer(beat.player)
	starred.emit(beat.player, beat.occasion)
	impact.play(cue)
	dice.dismiss()
	if beat.big:
		table.punch()
		Sounds.play(&"hit")


## The heaviest words need a rest between them, or they stop being funny.
func _strength(beat: Beat) -> int:
	if Preferences.language < Lines.RAW:
		return Preferences.language
	var now := Time.get_ticks_msec()
	if beat.big and now - _last_raw_ms >= RAW_EVERY_MS:
		_last_raw_ms = now
		return Lines.RAW
	return Lines.LIGHT


func _walk(event: Dictionary, by_card: bool) -> float:
	var player: int = event["player"]
	var from: int = event["from"]
	var to: int = event["to"]
	# A card may send somebody a few spaces back. More than that is a trip around.
	var backwards := by_card and posmod(from - to, table.circuit.count) <= 6
	return table.walk(player, from, to, backwards)


## The card has the whole screen to itself so every viewer sees it clearly.
func show_card(notice: CardReveal.Notice) -> void:
	impact.clear()
	impact.wait(CardReveal.LONGEST_SECONDS)
	dice.dismiss()
	card_layer.tell(notice)
