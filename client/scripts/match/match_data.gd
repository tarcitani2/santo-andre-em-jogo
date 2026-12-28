class_name MatchData
extends RefCounted
## Typed reading of what the server sent. It never computes a rule or an official value.

const NOBODY := -1
const NO_PRICE := -1
const BANK := "o banco"
## The shortest loan there is.
const MIN_TERM := 2

var me: int = NOBODY
var room: Dictionary = {}
var board: Dictionary = {}
var view: Dictionary = {}
## Board space of each property, in the order the server uses.
## How the bank decides: what moves a name and what each tier is worth.
var credit_rules: Dictionary = {}
var property_spaces: Array = []
## What the bank pays to whoever goes past the start.
var salary := 0
## Holiday whose cards are in the decks, or empty.
var season := ""


func start(match_start: Dictionary) -> void:
	board = match_start["board"]
	property_spaces = match_start["property_spaces"]
	salary = match_start["salary"]
	credit_rules = match_start["credit"]
	var holiday: Variant = match_start.get("season")
	season = "" if holiday == null else String(holiday)
	view = match_start["view"]


func set_room(next: Dictionary) -> void:
	room = next


# --- People ---

func members() -> Array:
	return room.get("members", [])


func member(id: int) -> Dictionary:
	for item: Dictionary in members():
		if item["id"] == id:
			return item
	return {}


func player_name(id: int) -> String:
	return member(id).get("name", "Alguém")


## "Você" where the sentence is about whoever is reading.
func you_or_name(id: int) -> String:
	return "Você" if id == me else player_name(id)


func character(id: int) -> int:
	return member(id).get("character", NOBODY)


func player_color(id: int) -> Color:
	return Cast.color(character(id))


## What the acting needs to put somebody on the scene.
func person(id: int) -> Dictionary:
	return {"id": id, "name": player_name(id), "character": character(id), "color": player_color(id)}


## The vote to move on without somebody who takes too long: who, who already agreed and how many
## have to. Empty while nobody does.
func skip_vote() -> Dictionary:
	var vote: Variant = room.get("skip_vote")
	return {} if vote == null else vote


## Whom the table waits for, or nobody.
func missing_player() -> int:
	var pause: Variant = room.get("pause")
	return NOBODY if pause == null else int(pause["waiting_for"])


func is_connected_now(id: int) -> bool:
	return member(id).get("connected", false)


func is_host() -> bool:
	return room.get("host") == me


# --- Board ---

func spaces() -> Array:
	return board["spaces"]


func space_name(index: int) -> String:
	return spaces()[index]["name"]


func neighborhood(id: String) -> Dictionary:
	for item: Dictionary in board["neighborhoods"]:
		if item["id"] == id:
			return item
	return {"id": id, "name": id, "color": "#8b8fa6"}


func property_count() -> int:
	return property_spaces.size()


func space_of(property: int) -> int:
	return property_spaces[property]


func property_at(space: int) -> int:
	return property_spaces.find(space)


func deed(property: int) -> Dictionary:
	return spaces()[property_spaces[property]]


func is_company(property: int) -> bool:
	return deed(property)["kind"] == "company"


func property_short(property: int) -> String:
	return deed(property).get("short", deed(property)["name"])


func property_names(ids: Array) -> String:
	var names: Array[String] = []
	for id: int in ids:
		names.append(property_short(id))
	return ", ".join(names)


func property_color(property: int) -> Color:
	var space := deed(property)
	return Color(String(neighborhood(space["neighborhood"])["color"])) if space["kind"] == "street" else Palette.TRANSIT


func streets_of_neighborhood(id: String) -> Array[int]:
	var result: Array[int] = []
	for property: int in property_count():
		if deed(property).get("neighborhood", "") == id:
			result.append(property)
	return result


# --- State ---

func title(property: int) -> Dictionary:
	return view["properties"][property]


func owner_of(property: int) -> int:
	return _id(title(property)["owner"])


## My streets under my feet where one more level may be raised right now.
func street_to_build() -> int:
	var here := property_at(int(player(me).get("position", 0)))
	return here if here != NOBODY and not (title(here).get("build_options", []) as Array).is_empty() else NOBODY


## What the bank pays me for a property of mine, or NO_PRICE.
func bank_price(property: int) -> int:
	var price: Variant = title(property).get("bank_price")
	return NO_PRICE if price == null else int(price)


## What I keep after partners' shares when selling this property to the bank right now, or NO_PRICE.
func bank_proceeds(property: int) -> int:
	var proceeds: Variant = title(property).get("bank_proceeds")
	return NO_PRICE if proceeds == null else int(proceeds)


func quote(property: int) -> int:
	return title(property)["quote"]


func rent(property: int) -> int:
	return title(property)["rent"]


## Level of the works, from 0 to 3.
func level(property: int) -> int:
	var building: Variant = title(property).get("building")
	return 0 if building == null else int(building["level"])


func properties_of(id: int) -> Array[int]:
	var result: Array[int] = []
	for property: int in property_count():
		if owner_of(property) == id:
			result.append(property)
	return result


func player(id: int) -> Dictionary:
	for item: Dictionary in view["players"]:
		if item["id"] == id:
			return item
	return {}


func my_cash() -> int:
	return view["my_cash"]


func my_worth() -> int:
	return view.get("my_net_worth", 0)


func my_cards() -> Array:
	return view.get("my_cards", [])


func my_loans() -> Array:
	return view.get("my_loans", [])


## What I have to pay besides the loans, now or when my turn comes.
func my_bills() -> Array:
	return view.get("my_bills", [])


## Loans that I pay, or that are paid to me.
func loans_where(i_owe: bool) -> Array:
	return my_loans().filter(func(loan: Dictionary) -> bool: return (int(loan["borrower"]) == me) == i_owe)


## All that I owe, to the bank and to the others.
func my_debt() -> int:
	var add := func(sum: int, item: Dictionary) -> int: return sum + int(item.get("balance", item.get("amount", 0)))
	return (loans_where(true) + my_bills()).reduce(add, 0)


func turn() -> int:
	return view["turn"]


func is_my_turn() -> bool:
	return turn() == me


## Whether this is a moment of my turn to build, play cards and pay before the time.
func may_manage() -> bool:
	return is_my_turn() and phase_kind() in ["awaiting_roll", "awaiting_end_turn"]


func phase() -> Dictionary:
	return view["phase"]


func phase_kind() -> String:
	return view["phase"]["kind"]


func debt() -> Dictionary:
	return phase().get("debt", {})


func debt_creditor() -> int:
	return _id(debt().get("creditor"))


## Time left in ms to settle a debt forced by the table, or -1 if none.
func debt_deadline_ms() -> int:
	var ms: Variant = view.get("debt_deadline_ms")
	return -1 if ms == null else int(ms)


func is_debt_forced() -> bool:
	return debt_deadline_ms() >= 0


func negotiations() -> Array:
	return view["negotiations"]


func sales() -> Array:
	return view.get("sales", [])


func has_open_window() -> bool:
	return negotiations().any(func(item: Dictionary) -> bool: return item["stage"]["stage"] == "window")


## The dispute that deserves the centre of the table: a window first, then a pending choice.
func hot_negotiation() -> Dictionary:
	for stage: String in ["window", "deciding"]:
		for item: Dictionary in negotiations():
			if item["stage"]["stage"] == stage:
				return item
	return {}


func is_bankrupt(id: int) -> bool:
	return player(id).get("bankrupt", false)


func is_jailed(id: int) -> bool:
	return player(id).get("jailed") != null


func city() -> Dictionary:
	return view.get("city", {"weather": "clear", "events": []})


## Whether the Christmas train left something here and still has to come back.
func has_train() -> bool:
	return view.get("gift_train") != null


## Spaces with a present.
func gifts() -> Array[int]:
	var result: Array[int] = []
	if has_train():
		for space: int in view["gift_train"]["gifts"]:
			result.append(space)
	return result


func golden_gift() -> int:
	var golden: Variant = view["gift_train"].get("golden") if has_train() else null
	return NOBODY if golden == null else int(golden)


## Rounds until the train takes back what nobody got.
func gift_rounds() -> int:
	return int(view["gift_train"]["rounds_left"]) if has_train() else 0


func proposals_left() -> int:
	return int(view.get("my_proposals_left", 0))


func longest_term() -> int:
	var credit: Dictionary = view.get("my_credit", {})
	return credit.get("max_installments", MIN_TERM)


func name_of(who: Variant) -> String:
	return BANK if _id(who) == NOBODY else player_name(_id(who))


## Cash, streets, cards, credits, passes and shares of one side of a deal, one item per line.
## `shown` are the cards and credits that this deal reveals. One's own are always known.
func describe_side(bundle: Dictionary, shown := {}) -> Array[String]:
	var parts: Array[String] = []
	if bundle.get("cash", 0) > 0:
		parts.append(GameClient.format_money(bundle["cash"]))
	for property: int in bundle.get("properties", []):
		parts.append(property_short(property))
	for id: int in bundle.get("cards", []):
		var card := _with_id(shown.get("cards", []) + my_cards(), id)
		parts.append("uma carta" if card.is_empty() else "carta %s" % Cards.title(card["code"]))
	for id: int in bundle.get("loans", []):
		var loan := _with_id(shown.get("loans", []) + my_loans(), id)
		parts.append("um crédito" if loan.is_empty() else "crédito de %d × %s com %s" % [int(loan["remaining"]), GameClient.short_money(loan["installment"]), player_name(loan["borrower"])])
	for item: Dictionary in bundle.get("passes", []):
		parts.append("%d visitas grátis em %s" % [item["visits"], property_short(item["property"])])
	for item: Dictionary in bundle.get("shares", []):
		parts.append("%d%% do aluguel de %s" % [int(item["bps"]) / 100, property_short(item["property"])])
	return parts


func _with_id(items: Array, id: int) -> Dictionary:
	for item: Dictionary in items:
		if int(item["id"]) == id:
			return item
	return {}


func _id(who: Variant) -> int:
	return NOBODY if who == null else int(who)
