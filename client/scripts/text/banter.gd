class_name Banter
extends RefCounted
## What the characters say and do when something happens. Teasing between friends.
## The line depends only on the event, so the whole table reads the same joke.


class Line:
	var player: int
	var text: String
	var pose: Figure.Pose

	func _init(player_: int, text_: String, pose_: Figure.Pose) -> void:
		player = player_
		text = text_
		pose = pose_


const REFUSED: Array[String] = ["Nem na Black Friday.", "Vou fingir que não li.", "Com esse valor? Nem a calçada.", "Obrigado, já ri hoje."]
const RIVAL: Array[String] = ["Espera, eu pago mais!", "Opa, também quero!", "Segura esse negócio aí!"]
const WON: Array[String] = ["Agora é minha!", "Já mandei fazer a placa nova.", "Pode tirar suas coisas."]
const SOLD: Array[String] = ["Foi um prazer. Caro, mas um prazer.", "Troco eu não dou.", "Cuida bem dela."]
const KEPT: Array[String] = ["Pensando bem, fico com ela.", "Vocês me ofendem com esses valores."]
const RENT_PAID: Array[String] = ["Isso é aluguel ou resgate?", "Só parei para amarrar o tênis!", "Tem desconto à vista?"]
const RENT_RECEIVED: Array[String] = ["Volte sempre!", "Aceito Pix.", "A casa agradece."]
const TAXED: Array[String] = ["Meu dinheirinho…", "Lá se foi o churrasco."]
const BOUGHT: Array[String] = ["Vista linda para o trem.", "Essa valoriza, escuta o que eu digo.", "Primeiro o terreno, depois o império."]
const IN_DEBT: Array[String] = ["Alguém quer comprar uma rua? Hoje?", "Calma, eu tenho um plano. Quase."]
const BANKRUPT: Array[String] = ["Foi bom enquanto durou.", "Alguém me dá carona?"]


## `owner` is who received the offer that has just been closed, which the event does not repeat.
static func react(event: Dictionary, owner: int) -> Array[Line]:
	var lines: Array[Line] = []
	match String(event["event"]):
		"rival_offer":
			lines.append(_line(event["buyer"], RIVAL, event, Figure.Pose.WAVE))
		"deal_closed":
			lines.append(_line(event["buyer"], WON, event, Figure.Pose.CHEER))
			lines.append(_line(event["owner"], SOLD, event, Figure.Pose.WAVE))
		"negotiation_closed":
			if event["reason"] == "refused" and owner != MatchData.NOBODY:
				lines.append(_line(owner, REFUSED, event, Figure.Pose.CLAP))
			elif event["reason"] == "owner_kept" and owner != MatchData.NOBODY:
				lines.append(_line(owner, KEPT, event, Figure.Pose.CLAP))
		"property_bought":
			lines.append(_line(event["player"], BOUGHT, event, Figure.Pose.CHEER))
		"obligation_paid":
			var creditor: Variant = event["creditor"]
			lines.append(_line(event["player"], TAXED if creditor == null else RENT_PAID, event, Figure.Pose.SLUMP))
			if creditor != null:
				lines.append(_line(creditor, RENT_RECEIVED, event, Figure.Pose.CHEER))
		"obligation_pending":
			lines.append(_line(event["player"], IN_DEBT, event, Figure.Pose.SLUMP))
		"player_bankrupt":
			lines.append(_line(event["player"], BANKRUPT, event, Figure.Pose.SLUMP))
		"match_finished":
			lines.append(Line.new(event["winner"], "Santo André é minha!", Figure.Pose.CHEER))
	return lines


static func _line(player: int, options: Array[String], event: Dictionary, pose: Figure.Pose) -> Line:
	return Line.new(player, options[absi(str(event).hash()) % options.size()], pose)
