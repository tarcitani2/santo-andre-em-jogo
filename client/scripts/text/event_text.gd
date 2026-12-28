class_name EventText
extends RefCounted
## One line of Portuguese for each public event of the match. Empty means nothing to tell.


static func describe(event: Dictionary, data: MatchData) -> String:
	var who := data.player_name(_id(event.get("player")))
	match String(event["event"]):
		"dice_rolled":
			var dice: Array = event["dice"]
			var stop := data.space_name(event["to"])
			if event["from"] == event["to"]:
				return "%s tirou %d e %d." % [who, dice[0], dice[1]]
			return "%s tirou %d e %d e parou em %s." % [who, dice[0], dice[1], stop]
		"player_moved":
			return "%s foi parar em %s." % [who, data.space_name(event["to"])]
		"salary_paid":
			return "%s completou a volta e recebeu %s." % [who, _money(event)]
		"refund_paid":
			return "%s recebeu %s de restituição." % [who, _money(event)]
		"property_bought":
			return "%s comprou %s por %s." % [who, data.property_short(event["property"]), GameClient.short_money(event["price"])]
		"purchase_declined":
			return "%s deixou %s com o banco." % [who, data.property_short(event["property"])]
		"fare_rolled":
			var faces: Array = event["dice"]
			return "%s tirou %d na %s: tarifa de %s para %s." % [who, int(faces[0]) + int(faces[1]), data.property_short(event["property"]), _money(event), data.name_of(event["owner"])]
		"obligation_paid":
			return "%s pagou %s para %s." % [who, _money(event), data.name_of(event["creditor"])]
		"obligation_pending":
			return "%s deve %s para %s e precisa levantar dinheiro." % [who, _money(event), data.name_of(event["creditor"])]
		"player_bankrupt":
			return "%s faliu. O banco ficou com tudo e vai vender para pagar as dívidas." % who
		"estate_paid":
			return "O banco vendeu o que era de %s e pagou %s para %s." % [who, _money(event), data.name_of(event["creditor"])]
		"player_removed":
			return "%s saiu da mesa. O que tinha voltou para o banco." % who
		"player_joined":
			return "%s chegou no meio da partida e já entrou na roda." % who
		"debt_forced":
			return "A mesa cobrou a dívida de %s (%s para %s): precisa vender propriedades ou declarar falência." % [who, _money(event), data.name_of(event["creditor"])]
		"turn_skipped":
			return "A mesa pulou a vez de %s, que demorou demais." % who
		"match_finished":
			return "%s venceu a partida!" % data.player_name(event["winner"])
		"city_event":
			return "%s! %s" % [Cards.title(event["code"]), Cards.face(event["code"]).rule]
		"gift_train_arrived":
			return "O Trem de Natal passou e deixou %d presentes no tabuleiro!" % (event["gifts"] as Array).size()
		"gift_opened":
			return "%s abriu um presente: %s." % [who, gift(event, data)]
		"gift_train_left":
			return _describe_farewell(event, data)
		"rent_covered":
			return "O banco pagou os %s que %s devia em %s." % [_money(event), who, data.property_short(event["property"])]
		"deal_owed":
			return "%s ofereceu mais do que tinha. O negócio vale, e agora deve %s para %s." % [who, _money(event), data.name_of(event["creditor"])]
		"city_event_ended":
			return "%s acabou." % Cards.title(event["code"])
	return _describe_deal(event, data) if event.has("negotiation") else _describe_rest(event, data, who)


## What came out of the box, in a few words.
static func gift(event: Dictionary, data: MatchData) -> String:
	var inside: Dictionary = event["gift"]
	match String(inside["type"]):
		"cash":
			return GameClient.short_money(inside["amount"])
		"works":
			return "obra nível %d em %s" % [int(inside["level"]), data.property_short(inside["property"])]
		"rents":
			return "%d aluguéis por conta do banco" % int(inside["visits"])
		"card":
			return "uma carta para a mão"
		"coal":
			return "carvão, e uma conta de %s" % GameClient.short_money(inside["amount"])
	return "a chave de %s" % data.property_short(inside["property"])


static func _describe_farewell(event: Dictionary, data: MatchData) -> String:
	var names: Array[String] = []
	for id: int in event["consoled"]:
		names.append(data.player_name(id))
	if names.is_empty():
		return "O Trem de Natal foi embora. Todo mundo ganhou alguma coisa."
	return "O Trem de Natal foi embora. Panetone e %s para quem ficou sem: %s." % [_money(event), ", ".join(names)]


static func _describe_deal(event: Dictionary, data: MatchData) -> String:
	var buyer := data.player_name(_id(event.get("buyer")))
	var owner := data.player_name(_id(event.get("owner")))
	match String(event["event"]):
		"offer_published":
			return "%s fez uma proposta para %s." % [buyer, owner]
		"offer_countered":
			return "%s fez uma contraproposta." % data.player_name(event["by"])
		"window_opened":
			return "%s pré-aceitou. Alguém paga mais?" % data.player_name(event["by"])
		"rival_offer":
			return "%s entrou na disputa." % buyer
		"offer_expired":
			return "A oferta de %s perdeu a validade." % buyer
		"decision_pending":
			return "Tempo esgotado. %s escolhe." % owner
		"deal_closed":
			return "Negócio fechado: %s ficou com %s." % [buyer, data.property_names(event["terms"]["receives"]["properties"])]
		"negotiation_closed":
			return {
				"refused": "Proposta recusada.", "withdrawn": "Proposta retirada.", "owner_kept": "O dono desistiu de vender.",
			}.get(event["reason"], "A negociação caiu: as condições mudaram.")
	return ""


static func _describe_rest(event: Dictionary, data: MatchData, who: String) -> String:
	var lender := data.name_of(event.get("lender", event.get("creditor")))
	var borrower := data.player_name(_id(event.get("borrower", event.get("debtor"))))
	match String(event["event"]):
		"sale_published":
			for sale: Dictionary in data.sales():
				if sale["id"] == event["listing"]:
					return "%s anunciou %s." % [data.player_name(event["owner"]), data.property_names(sale["terms"]["receives"]["properties"])]
		"rent_waived":
			return "%s passou de graça por %s." % [who, data.property_short(event["property"])]
		"share_paid":
			return "%s recebeu %s como sócio de %s." % [data.player_name(event["partner"]), _money(event), data.property_short(event["property"])]
		"building_raised":
			return "%s ergueu obra nível %d em %s." % [who, event["level"], data.property_short(event["property"])]
		"building_sold":
			return "%s vendeu um nível da obra em %s." % [who, data.property_short(event["property"])]
		"property_sold_to_bank":
			return "%s vendeu %s ao banco por %s." % [who, data.property_short(event["property"]), GameClient.short_money(event["price"])]
		"permit_requested":
			return "%s pediu licença para construir em %s." % [data.player_name(event["from"]), data.property_short(event["property"])]
		"permit_answered":
			return "%s %s a obra em %s." % [data.player_name(event["by"]), "liberou" if event["accepted"] else "negou", data.property_short(event["property"])]
		"bank_loan_taken":
			return "%s pegou dinheiro com o banco." % who
		"loan_paid_ahead":
			return ("%s quitou a dívida com %s." if event["settled"] else "%s adiantou parcelas para %s.") % [who, data.name_of(event["creditor"])]
		"loan_proposed":
			return "%s e %s estão conversando sobre dinheiro." % [lender, borrower]
		"loan_refused":
			return "Empréstimo recusado."
		"loan_signed":
			return "%s emprestou dinheiro para %s." % [lender, borrower]
		"installment_late":
			return "%s atrasou uma parcela." % who
		"foreclosed":
			return "%s perdeu %s, que estava em garantia." % [borrower, data.property_short(event["property"])]
		"debt_forgiven":
			return "%s perdoou %s de %s." % [lender, _money(event), borrower]
		"installments_agreed":
			return "%s aceitou receber de %s em parcelas." % [lender, borrower]
		"card_drawn":
			return "%s guardou uma carta." % who if event.get("code") == null else "%s tirou %s." % [who, Cards.title(event["code"])]
		"attack_opened":
			return "%s jogou %s em %s!" % [data.player_name(event["by"]), Cards.title(event["code"]), _target(event, data)]
		"attack_blocked":
			return "%s bloqueou a sabotagem!" % data.player_name(event["by"])
		"attack_landed":
			return "%s pegou em %s." % [Cards.title(event["code"]), _target(event, data)]
		"attack_failed":
			return "A sabotagem de %s não pegou em ninguém." % data.player_name(event["by"])
		"card_effect":
			return "%s usou %s." % [who, Cards.title(event["code"])]
		"sent_to_jail":
			return "%s foi para a prisão." % who
		"released_from_jail":
			return _describe_release(event, data, who)
	return ""


static func _describe_release(event: Dictionary, data: MatchData, who: String) -> String:
	match String(event["reason"]):
		"dice":
			return "%s tirou dupla e saiu da prisão." % who
		"card":
			return "%s saiu com habeas corpus." % who
		"blocked":
			return "%s voltou para onde estava." % who
		"time":
			return "O prazo acabou: %s sai e deve a fiança." % who
	var payer := _id(event["paid_by"])
	return "%s pagou a própria fiança." % who if payer in [_id(event["player"]), MatchData.NOBODY] else "%s pagou a fiança de %s." % [data.player_name(payer), who]


static func _target(event: Dictionary, data: MatchData) -> String:
	if event.get("target_property") != null:
		return data.property_short(event["target_property"])
	return data.player_name(_id(event.get("target_player")))


static func _money(event: Dictionary) -> String:
	return GameClient.short_money(event["amount"])


static func _id(who: Variant) -> int:
	return MatchData.NOBODY if who == null else int(who)
