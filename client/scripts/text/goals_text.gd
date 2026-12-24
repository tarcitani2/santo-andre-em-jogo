class_name GoalsText
extends RefCounted
## The conditions of victory in Portuguese. Every line completes "Vence primeiro quem…".

const MINUTE_MS := 60_000
const REASONS: Dictionary[String, String] = {
	"last_standing": "Foi quem sobrou na mesa.",
	"time_up": "Tinha o maior patrimônio quando o tempo acabou.",
	"net_worth": "Chegou primeiro à meta de patrimônio.",
	"neighborhoods": "Completou primeiro os bairros da meta.",
}


static func lines(goals: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if goals["time_limit_ms"] != null:
		result.append("tiver mais patrimônio em %d min" % (int(goals["time_limit_ms"]) / MINUTE_MS))
	if goals["net_worth"] != null:
		result.append("juntar %s em patrimônio" % GameClient.short_money(goals["net_worth"]))
	if goals["neighborhoods"] != null:
		result.append("completar %s" % neighborhoods(goals["neighborhoods"]))
	result.append("ficar sozinho na mesa")
	return result


## One line for the match, where the clock already tells the time limit.
static func reminder(goals: Dictionary) -> String:
	var parts: Array[String] = []
	if goals["net_worth"] != null:
		parts.append(GameClient.short_money(goals["net_worth"]))
	if goals["neighborhoods"] != null:
		parts.append(neighborhoods(goals["neighborhoods"]))
	if not parts.is_empty():
		return "Meta: " + " ou ".join(parts)
	return "" if goals["time_limit_ms"] != null else "Vence quem ficar sozinho na mesa"


static func neighborhoods(count: int) -> String:
	return "1 bairro" if count == 1 else "%d bairros" % count


## Streets and companies together.
static func titles(count: int) -> String:
	return "1 título" if count == 1 else "%d títulos" % count


## Minutes and seconds, always rounded up so that zero really means the end.
static func clock(milliseconds: int) -> String:
	var seconds := ceili(milliseconds / 1000.0)
	return "%d:%02d" % [seconds / 60, seconds % 60]
