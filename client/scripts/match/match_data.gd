class_name MatchData
extends RefCounted
## Typed reading of what the server sent. It never computes a rule or an official value.

const NOBODY := -1

var me: int = NOBODY
var room: Dictionary = {}
var board: Dictionary = {}
var view: Dictionary = {}
var property_spaces: Array = []


func start(match_start: Dictionary) -> void:
	board = match_start["board"]
	property_spaces = match_start["property_spaces"]
	view = match_start["view"]


func members() -> Array:
	return room.get("members", [])


func member(id: int) -> Dictionary:
	for item: Dictionary in members():
		if item["id"] == id:
			return item
	return {}


func player_name(id: int) -> String:
	return member(id).get("name", "Alguém")


func player_color(id: int) -> Color:
	return Cast.person(member(id).get("avatar", NOBODY)).coat


func is_host() -> bool:
	return room.get("host") == me


func spaces() -> Array:
	return board["spaces"]


func neighborhood_color(id: String) -> Color:
	for item: Dictionary in board["neighborhoods"]:
		if item["id"] == id:
			return Color(String(item["color"]))
	return Palette.NEUTRAL


func property_count() -> int:
	return property_spaces.size()


func property_name(property: int) -> String:
	return spaces()[property_spaces[property]]["name"]


func property_names(ids: Array) -> String:
	var names: Array[String] = []
	for id: int in ids:
		names.append(property_name(id))
	return ", ".join(names)


func owner_of(property: int) -> int:
	var holder: Variant = view["properties"][property]["owner"]
	return NOBODY if holder == null else int(holder)


func quote(property: int) -> int:
	return view["properties"][property]["quote"]


func rent(property: int) -> int:
	return view["properties"][property]["rent"]


func properties_of(player: int) -> Array[int]:
	var result: Array[int] = []
	for id: int in property_count():
		if owner_of(id) == player:
			result.append(id)
	return result


func my_cash() -> int:
	return view["my_cash"]


func turn() -> int:
	return view["turn"]


func is_my_turn() -> bool:
	return turn() == me


func phase() -> Dictionary:
	return view["phase"]


func negotiations() -> Array:
	return view["negotiations"]


func has_open_window() -> bool:
	return negotiations().any(func(item: Dictionary) -> bool: return item["stage"]["stage"] == "window")


func is_bankrupt(player: int) -> bool:
	for item: Dictionary in view["players"]:
		if item["id"] == player:
			return item["bankrupt"]
	return false


func describe_side(bundle: Dictionary) -> String:
	var parts: Array[String] = []
	if bundle["cash"] > 0:
		parts.append(GameClient.format_money(bundle["cash"]))
	if not bundle["properties"].is_empty():
		parts.append(property_names(bundle["properties"]))
	return " + ".join(parts) if not parts.is_empty() else "nada"
