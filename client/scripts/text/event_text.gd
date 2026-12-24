class_name EventText
extends RefCounted
## One line of Portuguese for each public event of the match.


static func describe(event: Dictionary, data: MatchData) -> String:
	var who: String = data.player_name(event.get("player", MatchData.NOBODY))
	match String(event["event"]):
		"dice_rolled":
			var dice: Array = event["dice"]
			var stop: Dictionary = data.spaces()[event["to"]]
			return "%s tirou %d e %d e parou em %s." % [who, dice[0], dice[1], stop["name"]]
		"salary_paid":
			return "%s completou a volta e recebeu %s." % [who, _money(event)]
		"refund_paid":
			return "%s recebeu %s de restituição." % [who, _money(event)]
		"property_bought":
			var price := GameClient.short_money(event["price"])
			return "%s comprou %s por %s." % [who, data.property_name(event["property"]), price]
		"purchase_declined":
			return "%s deixou %s com o banco." % [who, data.property_name(event["property"])]
		"obligation_paid":
			return "%s pagou %s para %s." % [who, _money(event), _creditor(event, data)]
		"obligation_pending":
			return "%s deve %s para %s e precisa levantar dinheiro." % [
				who, _money(event), _creditor(event, data)
			]
		"player_bankrupt":
			return "%s faliu. As ruas voltaram para o banco." % who
		"match_finished":
			return "%s venceu a partida!" % data.player_name(event["winner"])
		"offer_published":
			return "%s fez uma proposta para %s." % [_buyer(event, data), _owner(event, data)]
		"offer_countered":
			return "%s fez uma contraproposta." % data.player_name(event["by"])
		"window_opened":
			return "%s aceitou. Alguém paga mais?" % data.player_name(event["by"])
		"rival_offer":
			return "Espera! %s entrou na disputa." % _buyer(event, data)
		"offer_expired":
			return "A oferta de %s perdeu a validade." % _buyer(event, data)
		"decision_pending":
			return "Tempo esgotado. %s decide." % _owner(event, data)
		"deal_closed":
			var terms: Dictionary = event["terms"]
			return "Negócio fechado: %s ficou com %s." % [
				_buyer(event, data), data.property_names(terms["receives"]["properties"])
			]
		"negotiation_closed":
			return _closing(event["reason"])
	return ""


static func _closing(reason: String) -> String:
	match reason:
		"refused":
			return "Proposta recusada."
		"withdrawn":
			return "Proposta retirada."
		"owner_kept":
			return "O dono desistiu de vender."
	return "A negociação caiu: as condições mudaram."


static func _money(event: Dictionary) -> String:
	return GameClient.short_money(event["amount"])


static func _creditor(event: Dictionary, data: MatchData) -> String:
	return "o banco" if event["creditor"] == null else data.player_name(event["creditor"])


static func _buyer(event: Dictionary, data: MatchData) -> String:
	return data.player_name(event["buyer"])


static func _owner(event: Dictionary, data: MatchData) -> String:
	return data.player_name(event["owner"])
