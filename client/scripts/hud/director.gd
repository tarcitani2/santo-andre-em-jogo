class_name Director
extends Node
## Turns public events into camera, faces, sounds and one line of news. It never decides a
## result and never makes the table wait: what is on the papers is always the last state.
##
## One strong scene at a time. Whatever is late or repeated becomes just a line.

const RAW_EVERY_MS := 45_000
const CARD_SECONDS := 3.2
const SOUNDS: Dictionary[String, StringName] = {
	"property_bought": &"cash", "obligation_paid": &"cash", "refund_paid": &"cash", "salary_paid": &"cash", "offer_published": &"poster",
	"sale_published": &"poster", "offer_countered": &"poster", "rival_offer": &"poster", "window_opened": &"whistle", "deal_closed": &"stamp",
	"negotiation_closed": &"refused", "player_bankrupt": &"bankrupt", "match_finished": &"victory", "building_raised": &"stamp",
	"attack_opened": &"whistle", "attack_blocked": &"stamp", "attack_landed": &"refused", "sent_to_jail": &"cell", "released_from_jail": &"cash",
	"city_event": &"siren", "loan_signed": &"stamp", "foreclosed": &"refused", "card_drawn": &"card",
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


var table: Table
var impact: Impact
var news: News
var dice: DiceView
var card_layer: CardReveal

var _data: MatchData
## Who received each offer seen so far, because closing events do not repeat it.
var _owners: Dictionary[int, int] = {}
var _last_buyers: Dictionary[int, int] = {}
var _last_raw_ms := -RAW_EVERY_MS
var _session := 0


func start(data: MatchData) -> void:
	_session += 1
	_data = data
	_owners.clear()
	_last_buyers.clear()
	impact.clear()
	card_layer.clear()
	remember(data)


## Call it with every new state, before the events that came with the next one.
func remember(data: MatchData) -> void:
	_data = data
	for item: Dictionary in data.negotiations():
		_owners[item["id"]] = item["owner"]
		_last_buyers[item["id"]] = item["offers"][-1]["buyer"]


func perform(events: Array, data: MatchData) -> void:
	_data = data
	var delay := 0.0
	for event: Dictionary in events:
		match String(event["event"]):
			"dice_rolled":
				var faces: Array = event["dice"]
				dice.roll(faces[0], faces[1])
				Sounds.play(&"dice")
				delay = _walk(event, false)
				_tell(event, delay)
			"player_moved":
				delay = _walk(event, true)
				_tell(event, delay)
			_:
				_tell(event, maxf(delay, table.seconds_until_arrival()))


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
	if SOUNDS.has(kind):
		Sounds.play(SOUNDS[kind])
	if kind in ["player_bankrupt", "match_finished"]:
		impact.clear()
	if kind == "card_drawn" and event.get("code") != null:
		var drawer := int(event["player"])
		show_card(event["code"], _data.player_name(drawer), _data.character(drawer), "%s tirou Sorte ou Revés!" % _data.player_name(drawer))
	elif kind == "city_event":
		show_card(event["code"], "", -1, "Evento da cidade!")
	elif kind == "card_effect" and event.get("code") != null:
		var actor := int(event["player"])
		show_card(event["code"], _data.player_name(actor), _data.character(actor), "%s usou %s!" % [_data.player_name(actor), Cards.title(event["code"])])
	for beat: Beat in beats:
		play(beat, str(event).hash())


func _beats(event: Dictionary) -> Array[Beat]:
	var beats: Array[Beat] = []
	var add := func(who: Variant, occasion: StringName, big: bool, title: String) -> void:
		if who != null and int(who) != MatchData.NOBODY:
			beats.append(Beat.new(int(who), occasion, big, "%s %s" % [_data.player_name(int(who)), title]))
	match String(event["event"]):
		"rival_offer":
			var id: int = event["negotiation"]
			var displaced: int = _last_buyers.get(id, MatchData.NOBODY)
			# Whoever lost the lead sees their own face. The others see who dared, then the loser.
			if displaced != _data.me:
				add.call(event["buyer"], &"covers", true, "cobriu a oferta")
			if displaced != event["buyer"]:
				add.call(displaced, &"outbid", displaced == _data.me, "perdeu a dianteira")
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
		"obligation_paid":
			var creditor: Variant = event["creditor"]
			if creditor != null and int(creditor) == _data.me:
				add.call(creditor, &"gets_rent", false, "recebeu aluguel")
			else:
				add.call(event["player"], &"pays_rent", false, "pagou" if creditor == null else "pagou aluguel")
		"obligation_pending":
			add.call(event["player"], &"in_debt", true, "não tem como pagar")
		"debt_forgiven":
			add.call(event["debtor"], &"rescued", false, "respirou")
		"attack_opened":
			add.call(event["by"], &"attacks", true, "jogou sabotagem")
		"attack_blocked":
			add.call(event["by"], &"defends", true, "anulou tudo")
		"attack_landed":
			add.call(event.get("target_player"), &"attacked", true, "foi atingido em cheio")
		"sent_to_jail":
			add.call(event["player"], &"jailed", true, "vai para a prisão")
		"released_from_jail":
			add.call(event["player"], &"freed", false, "está na rua")
		"building_raised":
			add.call(event["player"], &"builds", false, "ergueu uma obra")
		"foreclosed":
			add.call(event["debtor"], &"foreclosed", true, "perdeu a garantia")
		"player_bankrupt":
			add.call(event["player"], &"bankrupt", true, "faliu")
	return beats


## `strength` is one of Lines, or below zero to choose it here.
func play(beat: Beat, salt: int, strength := -1) -> void:
	var person := _data.person(beat.player)
	var cue := Impact.Cue.new()
	cue.scene = Acting.scene(beat.occasion, person, _strength(beat) if strength < 0 else strength, salt)
	cue.title = beat.title
	cue.big = beat.big
	table.cheer(beat.player)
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
	var backwards := by_card and posmod(from - to, table.circuit.count) <= 3
	return table.walk(player, from, to, backwards)


## The card has the whole screen to itself so every viewer sees it clearly.
func show_card(code: String, player_name: String, character: int, headline: String) -> void:
	impact.clear()
	impact.wait(CARD_SECONDS)
	dice.dismiss()
	card_layer.show_card(code, player_name, character, headline)
