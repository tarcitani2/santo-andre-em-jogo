class_name Orders
extends RefCounted
## Every intention a person can send, with names and types. The server decides what happens.

var _client: GameClient


func _init(client: GameClient) -> void:
	_client = client


## One side of a deal. Everything is optional except that the whole must make sense.
static func bundle(cash := 0, properties: Array = [], cards: Array = [], loans: Array = [], passes: Array = [], shares: Array = []) -> Dictionary:
	return {"cash": cash, "properties": properties, "cards": cards, "loans": loans, "passes": passes, "shares": shares}


static func terms(gives: Dictionary, receives: Dictionary) -> Dictionary:
	return {"gives": gives, "receives": receives}


# --- Turn ---

func roll() -> void:
	_client.play({"action": "roll_dice"})


func buy() -> void:
	_client.play({"action": "buy_property"})


func decline() -> void:
	_client.play({"action": "decline_purchase"})


func pay() -> void:
	_client.play({"action": "pay_debt"})


func go_bankrupt() -> void:
	_client.play({"action": "declare_bankruptcy"})


func end_turn() -> void:
	_client.play({"action": "end_turn"})


# --- Works ---

func build(property: int, kind: String) -> void:
	_client.play({"action": "build", "property": property, "kind": kind})


func sell_building(property: int) -> void:
	_client.play({"action": "sell_building", "property": property})


func sell_to_bank(property: int) -> void:
	_client.play({"action": "sell_property", "property": property})


## `passage` is `{"property", "visits"}`, free visits on top of the fee, or nothing.
func request_permit(property: int, neighbor: int, fee: int, passage: Variant) -> void:
	_client.play({"action": "request_permit", "property": property, "neighbor": neighbor, "fee": fee, "pass": passage})


func answer_permit(request: int, accept: bool) -> void:
	_client.play({"action": "answer_permit", "request": request, "accept": accept})


# --- Deals ---

func publish_offer(owner: int, deal: Dictionary) -> void:
	_client.play({"action": "publish_offer", "owner": owner, "terms": deal})


func counter_offer(negotiation: Dictionary, deal: Dictionary) -> void:
	_client.play({"action": "counter_offer", "negotiation": negotiation["id"], "version": negotiation["offers"][0]["version"], "terms": deal})


func accept_offer(negotiation: Dictionary) -> void:
	_client.play({"action": "accept_offer", "negotiation": negotiation["id"], "version": negotiation["offers"][0]["version"]})


func close_offer(negotiation: Dictionary) -> void:
	_client.play({"action": "close_offer", "negotiation": negotiation["id"]})


func intervene(negotiation: Dictionary, deal: Dictionary) -> void:
	_client.play({"action": "intervene", "negotiation": negotiation["id"], "terms": deal})


func choose_offer(negotiation: Dictionary, offer: Dictionary) -> void:
	_client.play({"action": "choose_offer", "negotiation": negotiation["id"], "offer": offer["id"], "version": offer["version"]})


func keep_property(negotiation: Dictionary) -> void:
	_client.play({"action": "keep_property", "negotiation": negotiation["id"]})


func publish_sale(deal: Dictionary) -> void:
	_client.play({"action": "publish_sale", "terms": deal})


func accept_sale(listing: int) -> void:
	_client.play({"action": "accept_sale", "listing": listing})


func withdraw_sale(listing: int) -> void:
	_client.play({"action": "withdraw_sale", "listing": listing})


# --- Credit ---

func borrow(amount: int, installments: int) -> void:
	_client.play({"action": "borrow", "amount": amount, "installments": installments})


## The next installments of a loan of mine, before they are due.
func pay_ahead(loan: int, installments: int) -> void:
	_client.play({"action": "pay_ahead", "loan": loan, "installments": installments})


func propose_loan(lender: int, borrower: int, principal: int, installments: int, installment: int, collateral: Variant) -> void:
	_client.play({
		"action": "propose_loan", "lender": lender, "borrower": borrower, "principal": principal,
		"installments": installments, "installment": installment, "collateral": collateral})


func answer_loan(proposal: int, accept: bool) -> void:
	_client.play({"action": "answer_loan", "proposal": proposal, "accept": accept})


func withdraw_loan(proposal: int) -> void:
	_client.play({"action": "withdraw_loan", "proposal": proposal})


func foreclose() -> void:
	_client.play({"action": "foreclose"})


func forgive_debt(amount: int) -> void:
	_client.play({"action": "forgive_debt", "amount": amount})


func propose_installments(installments: int) -> void:
	_client.play({"action": "propose_installments", "installments": installments})


func answer_installments(accept: bool) -> void:
	_client.play({"action": "answer_installments", "accept": accept})


# --- Prison and cards ---

func pay_bail(player: int) -> void:
	_client.play({"action": "pay_bail", "player": player})


func play_card(card: int, target_property: Variant, target_player: Variant) -> void:
	_client.play({"action": "play_card", "card": card, "target_property": target_property, "target_player": target_player})


func use_defense(card: int) -> void:
	_client.play({"action": "use_defense", "card": card})


func discard(card: int) -> void:
	_client.play({"action": "discard_card", "card": card})


# --- Room ---

func set_ready(ready: bool) -> void:
	_client.room({"kind": "set_ready", "ready": ready})


func set_character(character: int) -> void:
	_client.room({"kind": "set_character", "character": character})


func set_goals(minutes: int, net_worth: int, neighborhoods: int) -> void:
	_client.room({"kind": "set_goals", "goals": {
		"time_limit_ms": minutes * 60_000 if minutes > 0 else null,
		"net_worth": net_worth if net_worth > 0 else null,
		"neighborhoods": neighborhoods if neighborhoods > 0 else null}})


func start_match() -> void:
	_client.room({"kind": "start_match"})


## Whether to end the turn of who has been deciding for too long.
func vote_skip(skip: bool) -> void:
	_client.room({"kind": "vote_skip", "skip": skip})


## Only the host: takes somebody out for good, or stops waiting for whoever dropped.
func kick(player: int) -> void:
	_client.room({"kind": "kick", "player": player})


func go_on() -> void:
	_client.room({"kind": "go_on"})


func vote_removal(player: int, remove: bool) -> void:
	_client.room({"kind": "vote_removal", "player": player, "remove": remove})
