class_name DevSituations
extends RefCounted
## Tables that are ready to use. A new line in `all` is a new button on the panel and a new
## stop of the automatic tour.
##
## Seats: 0 is me, 1 Bia, 2 Caio, 3 Maximiliana, 4 Edu and 5 Fernanda. Streets go by their number
## in data/board/santo-andre.json. In a new match the first thing with an identifier (offer,
## sale, loan) gets number 1, the next one number 2 and so on.

const ME := 0
const BIA := 1
const CAIO := 2
const MAX := 3
const EDU := 4
const FE := 5
const WINDOW_MS := 20_000
const THOUSAND := DevSteps.CENTS_PER_THOUSAND


## Instead of a dialog: opens the sheet of a street.
const READ := &"read"

class Situation:
	var title: String
	var note: String
	## What is already on the table when it appears.
	var setup: Array
	## What happens before the eyes of whoever is looking.
	var then: Array
	## Dialog that opens by itself, and what it is about.
	var dialog: StringName
	var about: Variant

	func _init(title_: String, note_: String, setup_: Array, then_: Array = [], dialog_ := &"", about_: Variant = null) -> void:
		title = title_
		note = note_
		setup = setup_
		then = then_
		dialog = dialog_
		about = about_


static func all() -> Dictionary[String, Array]:
	return {
		"Turno": [
			Situation.new("Partida nova", "Seis pessoas no Início, sem nada comprado.", [DevSteps.restart(), DevSteps.become(ME)]),
			Situation.new("Meio de jogo, minha vez", "Ruas, obras e cartas espalhadas.", _town()),
			Situation.new("Comprar uma rua", "Paro numa rua do banco.", _town(), [DevSteps.land(37)]),
			Situation.new("Comprar sem dinheiro", "A mesma parada, com R$ 50 mil.", _town([DevSteps.cash(ME, 50)]), [DevSteps.land(37)]),
			Situation.new("Comprar o Ponto da Esfirra", "A empresa do lado de cá, ainda do banco.", [DevSteps.restart(), DevSteps.become(ME)], [DevSteps.land(34)]),
			Situation.new("Comprar uma empresa", "Paro na Nova Limp, ainda do banco.", [DevSteps.restart(), DevSteps.become(ME)], [DevSteps.land(8)]),
			Situation.new("Pagar aluguel", "Paro numa rua da Bia.", _town(), [DevSteps.land(26)]),
			Situation.new("Comprar na Vila Assunção", "Paro na Baependi, ao lado da Visconde de Mauá.", [DevSteps.restart(), DevSteps.become(ME)], [DevSteps.land(30)]),
			Situation.new("Receber aluguel", "Bia para numa rua minha.", _town([DevSteps.turn(BIA)]), [DevSteps.land(9)]),
			Situation.new("Construir", "Parei de novo numa rua minha: janela de obras.", _town([DevSteps.land(11)]), [], &"works", 9),
			Situation.new("Parei na minha rua", "A tecla de construir aparece embaixo do tabuleiro.", _town(), [DevSteps.land(11)]),
			Situation.new("Cair no imposto", "Faz o L.", _town(), [DevSteps.land(39)]),
			Situation.new("Mesa com oito", "Todo mundo na tela, ninguém em cima de ninguém.", [DevSteps.restart(8), DevSteps.become(ME)]),
			Situation.new("Negociar com oito", "Sete pessoas para escolher.", _crowd(), [], &"trade", {}),
			Situation.new("Demorou demais", "Três minutos depois, posso votar para pular a Bia.", _town([DevSteps.turn(BIA)]), [DevSteps.skip(180_000)]),
			Situation.new("Ler uma rua minha", "A folha mais cheia: licença, obra e venda.", _town([DevSteps.works(16, 1)]), [], READ, 16),
			Situation.new("Obras de todo tipo", "Os quatro tipos, do primeiro ao último nível.", _town(_skyline())),
			Situation.new("Descartar carta", "Quatro cartas na mão.", _town([DevSteps.card(ME, "passe_livre")]), [DevSteps.draw("habeas_corpus")], &"hand"),
			Situation.new("Estou preso", "Tentar dupla ou pagar a fiança.", _town(), [DevSteps.jail(ME)]),
		],
		"Negócios": [
			Situation.new("Proposta para mim", "Bia quer a Mato Grosso.", _town(), [_offer(BIA, ME, 16, 700)]),
			Situation.new("Alguém paga mais?", "Relógio de 20 s. Posso cobrir.", _town([_offer(BIA, CAIO, 11, 500)]), [_accept(CAIO)]),
			Situation.new("Cobriram a minha oferta", "Fernanda passa na minha frente.", _town([_offer(ME, CAIO, 12, 500), _accept(CAIO)]), [_cover(FE, 12, 800)]),
			Situation.new("Escolher com quem fechar", "O relógio acabou com duas ofertas.", _town(_disputed()), []),
			Situation.new("Negócio fechado", "O relógio acaba e a rua muda de dono.", _town([_offer(ME, CAIO, 12, 500), _accept(CAIO)]), [DevSteps.skip(WINDOW_MS)]),
			Situation.new("Rua anunciada", "Caio pôs a dele à venda.", _town([DevSteps.play(CAIO, "publish_sale", {"terms": _deal(11, 500)})]), [], READ, 11),
			Situation.new("Caixa de propostas cheia", "Os quatro tipos de proposta juntos.", _town(_inbox()), [], &"inbox"),
		],
		"Cartas e cidade": [
			Situation.new("Sabotagem contra mim", "Tenho Tá no papel para anular.", _town([DevSteps.turn(CAIO)]), [_sabotage()]),
			Situation.new("Sabotagem anulada", "Mostro a carta a tempo.", _town([DevSteps.turn(CAIO), _sabotage()]), [DevSteps.use_card(ME, "ta_no_papel")]),
			Situation.new("Sabotagem acertou", "Ninguém defendeu.", _town([DevSteps.turn(CAIO), _sabotage()]), [DevSteps.skip(WINDOW_MS)]),
			Situation.new("Tirar Sorte ou Revés", "A carta aparece para todos.", _town(), [DevSteps.draw("vaquinha_de_aniversario")]),
			Situation.new("Carta para a mão", "Só eu vejo qual foi.", _town(), [DevSteps.draw("greve_na_porta")]),
			Situation.new("Carta que faz andar", "O peão espera todo mundo ler.", _town(), [DevSteps.draw("volta_ao_inicio")]),
			Situation.new("Evento da cidade", "Enchente num bairro sorteado.", _town(), [DevSteps.city_event("enchente")]),
			Situation.new("Vários eventos valendo", "Etiquetas da cidade cheias.", _town([DevSteps.city_event("enchente"), DevSteps.city_event("apagao"), DevSteps.city_event("festival_de_inverno")])),
		],
		"Dinheiro e fim": [
			Situation.new("Tarifa da ferrovia", "Paro na empresa da Fernanda e jogo os dados.", _town([DevSteps.land(14)]), [DevSteps.play(ME, "roll_dice")]),
			Situation.new("Tarifa: minha vez de jogar", "O botão e a dica antes dos dados.", _town(), [DevSteps.land(14)]),
			Situation.new("Tarifa que eu recebo", "Bia para na minha Nova Limp.", _town([DevSteps.owner(6, ME), DevSteps.turn(BIA), DevSteps.land(8)]), [DevSteps.play(BIA, "roll_dice")]),
			Situation.new("Tarifa sem dinheiro", "A cena e, depois, a dívida.", _town([DevSteps.cash(ME, 5), DevSteps.land(14)]), [DevSteps.play(ME, "roll_dice")]),
			Situation.new("Devo e não tenho", "Vender, pedir ou falir.", _town([DevSteps.cash(ME, 20)]), [DevSteps.land(25)]),
			Situation.new("Dívida cobrada (tem ruas)", "Bia demorou devendo, mas tem ruas para vender.", _town([DevSteps.turn(BIA), DevSteps.cash(BIA, 0), DevSteps.land(39)]), [DevSteps.skip(180_000)]),
			Situation.new("Dívida cobrada (sem ruas)", "Edu demorou devendo e não tem como pagar.", _town([DevSteps.turn(EDU), DevSteps.owner(3, MatchData.NOBODY), DevSteps.owner(25, MatchData.NOBODY), DevSteps.cash(EDU, 0), DevSteps.land(39)]), [DevSteps.skip(180_000)]),
			Situation.new("Alguém me deve", "Edu pede para parcelar.", _town([DevSteps.turn(EDU), DevSteps.cash(EDU, 10)]), [DevSteps.land(9), DevSteps.play(EDU, "propose_installments", {"installments": 3})]),
			Situation.new("Empréstimos correndo", "Devo ao banco e à Maximiliana; Edu me deve.", _town(_loans()), [], &"bank"),
			Situation.new("Alguém faliu", "Edu desiste.", _town([DevSteps.turn(EDU), DevSteps.cash(EDU, 0), DevSteps.land(25)]), [DevSteps.play(EDU, "declare_bankruptcy")]),
			Situation.new("Eu fali", "Continuo assistindo.", _town([DevSteps.cash(ME, 0), DevSteps.land(25)]), [DevSteps.play(ME, "declare_bankruptcy")]),
			Situation.new("Eu venci", "Tela de resultado.", _town(), DevSteps.victory(ME)),
			Situation.new("Outra pessoa venceu", "Resultado visto por quem perdeu.", _town(), DevSteps.victory(MAX)),
			Situation.new("Bia venceu", "O cartaz de outra personagem.", _town(), DevSteps.victory(BIA)),
			Situation.new("Fernanda venceu", "O cartaz de outra personagem.", _town(), DevSteps.victory(FE)),
		],
	}


static func find(title: String) -> Situation:
	for group: Array in all().values():
		for item: Situation in group:
			if item.title == title:
				return item
	return null


## A match on its way, with everybody owning something. I am in turn, about to roll.
static func _town(more: Array = []) -> Array:
	var steps: Array = [DevSteps.restart(), DevSteps.become(ME)]
	for estate: Array in [[ME, [7, 8, 9, 16]], [BIA, [17, 18, 19]], [CAIO, [6, 11, 12]], [MAX, [20, 21, 22]], [EDU, [3, 25]], [FE, [4, 10]]]:
		for property: int in estate[1]:
			steps.append(DevSteps.owner(property, estate[0]))
	for building: Array in [[7, 2, "commercial"], [8, 1, "residential"], [17, 3, "commercial"], [18, 1, "entertainment"], [21, 2, "industrial"], [11, 1, "residential"]]:
		steps.append(DevSteps.works(building[0], building[1], building[2]))
	for wallet: Array in [[ME, 1612], [BIA, 900], [CAIO, 3200], [MAX, 1100], [EDU, 640], [FE, 2000]]:
		steps.append(DevSteps.cash(wallet[0], wallet[1]))
	for spot: Array in [[ME, 5], [BIA, 27], [CAIO, 14], [MAX, 30], [EDU, 21], [FE, 12]]:
		steps.append(DevSteps.place(spot[0], spot[1]))
	for code: String in ["ta_no_papel", "propaganda"]:
		steps.append(DevSteps.card(ME, code))
	return steps + more


## Eight people, each one with a street.
static func _crowd() -> Array:
	var steps: Array = [DevSteps.restart(8), DevSteps.become(ME)]
	for player: int in 8:
		steps.append(DevSteps.owner(player + 7, player))
	return steps


static func _skyline() -> Array:
	var steps: Array = []
	var streets := [0, 1, 2, 3, 4, 5, 13, 14, 15, 21, 22, 23]
	var kinds := ["residential", "commercial", "industrial", "entertainment"]
	for index: int in streets.size():
		steps.append(DevSteps.owner(streets[index], index % 6))
		steps.append(DevSteps.works(streets[index], index % 3 + 1, kinds[index / 3]))
	return steps


static func _deal(street: int, thousands: int) -> Dictionary:
	return Orders.terms(Orders.bundle(thousands * THOUSAND), Orders.bundle(0, [street]))


static func _offer(buyer: int, holder: int, street: int, thousands: int) -> Dictionary:
	return DevSteps.play(buyer, "publish_offer", {"owner": holder, "terms": _deal(street, thousands)})


static func _accept(who: int) -> Dictionary:
	return DevSteps.play(who, "accept_offer", {"negotiation": 1, "version": 1})


static func _cover(who: int, street: int, thousands: int) -> Dictionary:
	return DevSteps.play(who, "intervene", {"negotiation": 1, "terms": _deal(street, thousands)})


static func _disputed() -> Array:
	return [_offer(BIA, ME, 16, 700), _accept(ME), _cover(FE, 16, 950), DevSteps.skip(WINDOW_MS)]


static func _sabotage() -> Dictionary:
	return DevSteps.use_card(CAIO, "fofoca_no_bairro", 9)


static func _inbox() -> Array:
	return [
		_offer(BIA, ME, 16, 700),
		DevSteps.play(CAIO, "publish_sale", {"terms": _deal(11, 500)}),
		DevSteps.owner(15, FE),
		DevSteps.play(FE, "request_permit", {"property": 15, "neighbor": 16, "fee": 50 * THOUSAND, "pass": {"property": 15, "visits": 2}}),
		_lend(MAX, MAX, ME, 9),
	]


static func _loans() -> Array:
	return [
		DevSteps.play(ME, "borrow", {"amount": 150 * THOUSAND, "installments": 3}),
		_lend(MAX, MAX, ME, 9), DevSteps.play(ME, "answer_loan", {"proposal": 2, "accept": true}),
		_lend(ME, ME, EDU, null), DevSteps.play(EDU, "answer_loan", {"proposal": 4, "accept": true}),
	]


static func _lend(by: int, lender: int, borrower: int, collateral: Variant) -> Dictionary:
	return DevSteps.play(by, "propose_loan", {
		"lender": lender, "borrower": borrower, "principal": 100 * THOUSAND, "installments": 3, "installment": 40 * THOUSAND, "collateral": collateral})
