class_name Cards
extends RefCounted
## Face of every card and city event: family, title, rule and drawing. The effect itself
## belongs to the server; this is only how it is told.

enum Family { DEFENSE, ATTACK, BOOST, LUCK, CITY }


class Face:
	var family: Family
	var title: String
	var rule: String
	var icon: String

	func _init(family_: Family, title_: String, rule_: String, icon_: String) -> void:
		family = family_
		title = title_
		rule = rule_
		icon = icon_


const FAMILY_NAMES: Dictionary[Family, String] = {
	Family.DEFENSE: "Defesa", Family.ATTACK: "Sabotagem", Family.BOOST: "Vantagem", Family.LUCK: "Sorte ou Revés", Family.CITY: "Município",
}
const FAMILY_COLORS: Dictionary[Family, Color] = {
	Family.DEFENSE: Palette.SIGNED, Family.ATTACK: Palette.STRIKE, Family.BOOST: Color("c79bff"), Family.LUCK: Palette.CLOCK, Family.CITY: Palette.TRANSIT,
}
const FAMILY_USES: Dictionary[Family, String] = {
	Family.DEFENSE: "Guarde. Vale como reação.", Family.ATTACK: "Guarde. Use na sua vez.", Family.BOOST: "Guarde. Use na sua vez.",
	Family.LUCK: "Resolva e descarte.", Family.CITY: "Vale para todos.",
}

static var _faces: Dictionary[String, Face] = {
	"troco_da_feira": Face.new(Family.LUCK, "Troco da feira", "Sobrou dinheiro do pastel. O banco paga.", "refund"),
	"conta_de_luz": Face.new(Family.LUCK, "Conta de luz", "Esqueceram o ar ligado. Pague ao banco.", "bulb_off"),
	"cpf_na_nota": Face.new(Family.LUCK, "CPF na nota", "Você pediu, valeu a pena. O banco paga.", "fine"),
	"multa_de_transito": Face.new(Family.LUCK, "Multa de trânsito", "Radar da Avenida dos Estados. Pague ao banco.", "auto"),
	"rateio_do_churrasco": Face.new(Family.LUCK, "Rateio do churrasco", "A carne foi você que escolheu. Pague a cada um.", "party"),
	"vaquinha_de_aniversario": Face.new(Family.LUCK, "Vaquinha", "É seu aniversário. Receba de cada um.", "gift"),
	"trem_expresso": Face.new(Family.LUCK, "Trem expresso", "Embarque direto para a Férrea do Planalto.", "rail"),
	"volta_ao_inicio": Face.new(Family.LUCK, "Volta ao início", "Vá para o Início e receba o salário.", "start"),
	"reforma_geral": Face.new(Family.LUCK, "Reforma geral", "Pague por nível de obra que você tem.", "works"),
	"flagrante": Face.new(Family.LUCK, "Flagrante", "Vá para a prisão, sem passar pelo Início.", "jail"),
	"atalho": Face.new(Family.LUCK, "Atalho", "Você conhece uma viela. Ande 3 casas.", "right"),
	"contramao": Face.new(Family.LUCK, "Contramão", "Rua errada. Volte 3 casas.", "left"),
	"ta_no_papel": Face.new(Family.DEFENSE, "Tá no papel", "Cancele uma sabotagem que acabou de sair.", "shield"),
	"habeas_corpus": Face.new(Family.DEFENSE, "Habeas corpus", "Saia da prisão agora, sem fiança.", "key"),
	"obra_parada": Face.new(Family.ATTACK, "Obra parada", "Uma rua fica sem obra até a próxima vez do dono.", "crane"),
	"fofoca_no_bairro": Face.new(Family.ATTACK, "Fofoca no bairro", "A cotação de uma rua cai 20% por 2 rodadas.", "gossip"),
	"greve_na_porta": Face.new(Family.ATTACK, "Greve na porta", "Uma rua não cobra aluguel por 1 rodada.", "strike"),
	"fiscal_na_obra": Face.new(Family.ATTACK, "Fiscal na obra", "O dono paga por nível de obra da rua escolhida.", "inspector"),
	"propaganda": Face.new(Family.BOOST, "Propaganda", "O aluguel de uma rua sua sobe 50% por 2 rodadas.", "megaphone"),
	"passe_livre": Face.new(Family.BOOST, "Passe livre", "O próximo aluguel que você pagaria sai de graça.", "pass"),
	"apagao": Face.new(Family.CITY, "Apagão", "Comércio e lazer rendem metade enquanto a luz não volta.", "bulb_off"),
	"enchente": Face.new(Family.CITY, "Enchente", "A água subiu. Comércio e lazer rendem menos.", "flood"),
	"festival_de_inverno": Face.new(Family.CITY, "Festival de Inverno", "Paranapiacaba lota. Aluguel 50% maior por lá.", "party"),
	"greve_dos_trens": Face.new(Family.CITY, "Greve dos trens", "A Férrea do Planalto não cobra tarifa.", "rail"),
	"corredor_novo": Face.new(Family.CITY, "Corredor novo", "Um bairro ganhou ônibus rápido. Cotação 10% maior para sempre.", "road"),
	"crise_industrial": Face.new(Family.CITY, "Crise industrial", "As fábricas pararam. Obras industriais rendem menos.", "factory"),
	"alta_dos_juros": Face.new(Family.CITY, "Alta dos juros", "Dinheiro ficou mais caro. Vale para empréstimos novos.", "rate_up"),
	"queda_dos_juros": Face.new(Family.CITY, "Queda dos juros", "Dinheiro ficou mais barato. Vale para empréstimos novos.", "rate_down"),
	"operacao_fiscal": Face.new(Family.CITY, "Operação fiscal", "Quem mais construiu paga uma taxa por nível de obra.", "inspector"),
	"feirao_da_casa_propria": Face.new(Family.CITY, "Feirão da casa própria", "Todo mundo quer comprar. Cotações 5% maiores.", "home"),
}
static var _unknown := Face.new(Family.LUCK, "Carta", "Carta desconhecida nesta versão.", "cards")


static func face(code: String) -> Face:
	return _faces.get(code, _unknown)


static func title(code: String) -> String:
	return face(code).title


static func needs_street(code: String) -> bool:
	return code in ["obra_parada", "fofoca_no_bairro", "greve_na_porta", "fiscal_na_obra", "propaganda"]


## Boosts go on one's own street, sabotage on somebody else's.
static func wants_own_street(code: String) -> bool:
	return code == "propaganda"


static func is_attack(code: String) -> bool:
	return face(code).family == Family.ATTACK
