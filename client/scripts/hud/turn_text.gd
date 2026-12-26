class_name TurnText
extends RefCounted
## What whoever has the turn is deciding, in a few words that everybody may read.

const TASKS: Dictionary[String, String] = {
	"awaiting_roll": "Lançar dados", "awaiting_purchase": "Comprar ou passar", "awaiting_payment": "Pagar a dívida",
	"awaiting_end_turn": "Fechar o turno", "awaiting_discard": "Descartar carta", "awaiting_fare": "Jogar pela tarifa",
}


static func task(data: MatchData) -> String:
	if data.view.get("attack") != null:
		return "Sabotagem no ar"
	if data.has_open_window():
		return "Disputa aberta"
	if data.phase_kind() == "awaiting_roll" and data.is_jailed(data.turn()):
		return "Sair da prisão"
	return TASKS.get(data.phase_kind(), "")


## What is wrong with somebody, or nothing.
static func trouble(data: MatchData, id: int) -> String:
	var player := data.player(id)
	if player["bankrupt"]:
		return "Saiu" if player.get("removed", false) else "Faliu"
	if not data.is_connected_now(id):
		return "Caiu"
	return "Na prisão" if player.get("jailed") != null else ""
