class_name DevSteps
extends RefCounted
## Words of the developer mode: each function writes one step that the server understands.
## See `DevStep` in crates/protocol and `TableChange` in crates/gameplay.

const CENTS_PER_THOUSAND := 100_000


static func restart(players := 6) -> Dictionary:
	return {"step": "restart", "players": players}


## Sees and plays as this person from now on.
static func become(player: int) -> Dictionary:
	return {"step": "become", "player": player}


static func bots(enabled: bool) -> Dictionary:
	return {"step": "bots", "enabled": enabled}


static func skip(ms: int) -> Dictionary:
	return {"step": "skip", "ms": ms}


## An ordinary move of anybody. The ordinary rules judge it.
static func play(player: int, action: String, fields := {}) -> Dictionary:
	return {"step": "play", "player": player, "command": {"action": action}.merged(fields)}


static func use_card(player: int, code: String, target: Variant = null) -> Dictionary:
	return {"step": "use_card", "player": player, "code": code, "target_property": target}


static func cash(player: int, thousands: int) -> Dictionary:
	return _arrange("cash", {"player": player, "amount": thousands * CENTS_PER_THOUSAND})


## `who` may be NOBODY, which gives the street back to the bank.
static func owner(property: int, who: int) -> Dictionary:
	return _arrange("owner", {"property": property, "owner": null if who == MatchData.NOBODY else who})


static func works(property: int, level: int, kind := "commercial") -> Dictionary:
	return _arrange("works", {"property": property, "building": null if level == 0 else {"kind": kind, "level": level}})


static func card(player: int, code: String) -> Dictionary:
	return _arrange("card", {"player": player, "code": code})


static func place(player: int, space: int) -> Dictionary:
	return _arrange("place", {"player": player, "space": space})


## Whoever is in turn stops there and everything that follows happens.
static func land(space: int) -> Dictionary:
	return _arrange("land", {"space": space})


static func draw(code: String) -> Dictionary:
	return _arrange("draw", {"code": code})


static func city_event(code: String) -> Dictionary:
	return _arrange("city_event", {"code": code})


## The Christmas train comes now, or comes back for the presents.
static func train(arrives: bool) -> Dictionary:
	return _arrange("train", {"arrives": arrives})


## Whoever is in turn opens this one: "cash", "works", "rents", "card", "coal" or "golden".
static func gift(type: String) -> Dictionary:
	var fields: Dictionary = {"cash": {"amount": 120 * CENTS_PER_THOUSAND}, "coal": {"amount": 40 * CENTS_PER_THOUSAND}, "rents": {"visits": 2},
		"works": {"otherwise": 90 * CENTS_PER_THOUSAND}, "card": {"otherwise": 60 * CENTS_PER_THOUSAND}}.get(type, {})
	return _arrange("gift", {"gift": {"type": type}.merged(fields)})


static func jail(player: int, jailed := true) -> Dictionary:
	return _arrange("jail", {"player": player, "jailed": jailed})


static func turn(player: int) -> Dictionary:
	return _arrange("turn", {"player": player})


static func next_dice(first: int, second: int) -> Dictionary:
	return _arrange("next_dice", {"dice": [first, second]})


## The end, with money enough to deserve it.
static func victory(winner: int) -> Array:
	return [cash(winner, 20_000), _arrange("finish", {"winner": winner})]


static func _arrange(what: String, fields: Dictionary) -> Dictionary:
	return {"step": "arrange", "change": {"set": what}.merged(fields)}
