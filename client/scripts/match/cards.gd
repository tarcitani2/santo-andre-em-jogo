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
	Family.LUCK: "Vale na hora, para quem tirou.", Family.CITY: "Vale para todos.",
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
	"bilhete_premiado": Face.new(Family.LUCK, "Bilhete premiado", "Você acertou na rifa da quermesse. O banco paga.", "medal"),
	"rodizio_na_figueiras": Face.new(Family.LUCK, "Rodízio na Figueiras", "Pediu a garrafa mais cara achando que era cortesia. Pague ao banco.", "party"),
	"pix_errado": Face.new(Family.LUCK, "Pix errado", "Alguém digitou a chave errada. Um jogador aleatório te paga R$ 80 mil.", "refund"),
	"golpe_do_pix": Face.new(Family.LUCK, "Golpe do Pix", "Clicou no link do falso entregador. Pague R$ 80 mil a um jogador aleatório.", "bag"),
	"desvio_do_gps": Face.new(Family.LUCK, "Desvio do GPS", "O aplicativo mandou cortar por dentro. Você vai parar numa casa aleatória da cidade.", "road"),
	"danca_das_cadeiras": Face.new(Family.LUCK, "Dança das cadeiras", "Alguém sentou no seu lugar! Você troca de posição no tabuleiro com outro jogador livre.", "trade"),
	"carona_furada": Face.new(Family.LUCK, "Carona furada", "Um amigo deu carona e te largou bem na porta de uma rua dele.", "auto"),
	"aposta_no_calcadao": Face.new(Family.LUCK, "Aposta na Oliveira Lima", "Tudo ou nada na banca do calçadão: ganha R$ 150 mil ou paga R$ 100 mil ao banco.", "dice"),
	"ta_no_papel": Face.new(Family.DEFENSE, "Tá no papel", "Cancela a sabotagem que acabou de sair.", "shield"),
	"chumbo_trocado": Face.new(Family.DEFENSE, "Chumbo trocado", "Anula a sabotagem e ainda faz o atacante pagar R$ 50 mil para quem defendeu!", "shield"),
	"habeas_corpus": Face.new(Family.DEFENSE, "Habeas corpus", "Tira da prisão na hora, sem pagar fiança.", "key"),
	"obra_parada": Face.new(Family.ATTACK, "Obra parada", "A obra de uma rua deixa de render por 1 rodada.", "crane"),
	"fofoca_no_bairro": Face.new(Family.ATTACK, "Fofoca no bairro", "A cotação de uma rua cai 20% por 2 rodadas.", "gossip"),
	"greve_na_porta": Face.new(Family.ATTACK, "Greve na porta", "Uma rua não cobra aluguel por 1 rodada.", "strike"),
	"fiscal_na_obra": Face.new(Family.ATTACK, "Fiscal na obra", "O dono paga multa por nível de obra da rua.", "inspector"),
	"pancadao_na_calcada": Face.new(Family.ATTACK, "Pancadão na calçada", "Som no talo de madrugada. A rua cai 30% na cotação e perde metade do aluguel por 2 rodadas.", "music"),
	"denuncia_anonima": Face.new(Family.ATTACK, "Denúncia anônima", "Ligaram pro 156 com o nome dele. Um rival livre vai direto para a prisão.", "go_to_jail"),
	"mao_boba": Face.new(Family.ATTACK, "Mão boba", "Distraiu no papo e pegou uma carta aleatória da mão de um rival.", "mask"),
	"pendurou_no_bar": Face.new(Family.ATTACK, "Pendurou no bar", "A turma saiu sem pagar e deixou no nome dele. O alvo te paga R$ 75 mil.", "fine"),
	"puxada_de_tapete": Face.new(Family.ATTACK, "Puxada de tapete", "Deu informação errada na esquina. Um rival livre recua 5 casas no tabuleiro.", "undo"),
	"propaganda": Face.new(Family.BOOST, "Propaganda", "O aluguel de uma rua sua sobe 50% por 2 rodadas.", "megaphone"),
	"passe_livre": Face.new(Family.BOOST, "Passe livre", "O próximo aluguel que você pagaria sai de graça.", "pass"),
	"hype_no_bairro": Face.new(Family.BOOST, "Hype no bairro", "Virou ponto da moda! Sua rua sobe 30% na cotação e cobra o dobro de aluguel por 2 rodadas.", "sparkle"),
	"carona_vip": Face.new(Family.BOOST, "Carona VIP", "Vá direto para qualquer rua livre da cidade para poder comprar na hora.", "crown"),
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
## When each kept card may be used and on whom, in the words of the rules.
const _TURN := "Na sua vez, antes de lançar os dados ou de encerrar."
const _RIVAL := "Uma rua de outra pessoa. A mesa tem 10 s para defender."
const _RIVAL_PLAYER := "Um amigo na mesa. A mesa tem 10 s para defender."
const _USES: Dictionary[String, Array] = {
	"ta_no_papel": ["Na hora em que alguém joga uma sabotagem. O botão aparece embaixo do tabuleiro.", "Protege qualquer rua atacada, sua ou de um amigo."],
	"chumbo_trocado": ["Na hora em que alguém joga uma sabotagem. O botão aparece embaixo do tabuleiro.", "Anula o ataque e cobra R$ 50 mil do atacante para você."],
	"habeas_corpus": [_TURN, "Você ou um amigo que esteja preso."],
	"obra_parada": [_TURN, _RIVAL],
	"fofoca_no_bairro": [_TURN, _RIVAL],
	"greve_na_porta": [_TURN, _RIVAL],
	"fiscal_na_obra": [_TURN, "Uma rua com obra de outra pessoa. A mesa tem 10 s para defender."],
	"pancadao_na_calcada": [_TURN, _RIVAL],
	"denuncia_anonima": [_TURN, "Um amigo que não esteja preso. A mesa tem 10 s para defender."],
	"mao_boba": [_TURN, "Um amigo com cartas na mão. A mesa tem 10 s para defender."],
	"pendurou_no_bar": [_TURN, _RIVAL_PLAYER],
	"puxada_de_tapete": [_TURN, "Um amigo que não esteja preso. A mesa tem 10 s para defender."],
	"propaganda": [_TURN, "Uma rua sua."],
	"passe_livre": [_TURN, "Você. Fica valendo até o próximo aluguel."],
	"hype_no_bairro": [_TURN, "Uma rua sua."],
	"carona_vip": [_TURN, "Qualquer rua ainda sem dono."],
}
## Cards that take money instead of giving it.
const _COSTS: Array[String] = ["conta_de_luz", "multa_de_transito", "rateio_do_churrasco", "reforma_geral", "operacao_fiscal", "fiscal_na_obra", "rodizio_na_figueiras", "golpe_do_pix", "pendurou_no_bar"]
static var _unknown := Face.new(Family.LUCK, "Carta", "Carta desconhecida nesta versão.", "cards")


static func codes() -> Array[String]:
	return _faces.keys()


static func face(code: String) -> Face:
	return _faces.get(code, _unknown)


static func title(code: String) -> String:
	return face(code).title


## `[title, text]` of when and on whom, for the cards that stay in the hand.
static func usage(code: String) -> Array[Array]:
	if not _USES.has(code):
		return []
	return [["Quando", _USES[code][0]], ["Em quem", _USES[code][1]]]


static func costs(code: String) -> bool:
	return code in _COSTS


static func is_defense_reaction(code: String) -> bool:
	return code in ["ta_no_papel", "chumbo_trocado"]


## Whether somebody may play it on this street.
static func fits(code: String, property: int, data: MatchData) -> bool:
	var holder := data.owner_of(property)
	if data.is_company(property):
		return false
	if wants_free_street(code):
		return holder == MatchData.NOBODY
	if holder == MatchData.NOBODY:
		return false
	if wants_own_street(code):
		return holder == data.me
	return holder != data.me and (code != "fiscal_na_obra" or data.level(property) > 0)


static func fits_player(code: String, player_id: int, data: MatchData) -> bool:
	if code == "habeas_corpus":
		return data.is_jailed(player_id)
	var player := data.player(player_id)
	if player_id == data.me or player.is_empty() or player["bankrupt"]:
		return false
	match code:
		"denuncia_anonima", "puxada_de_tapete":
			return not data.is_jailed(player_id)
		"mao_boba":
			return int(player.get("cards", 0)) > 0
		"pendurou_no_bar":
			return true
	return false


static func needs_street(code: String) -> bool:
	return code in ["obra_parada", "fofoca_no_bairro", "greve_na_porta", "fiscal_na_obra", "pancadao_na_calcada", "propaganda", "hype_no_bairro", "carona_vip"]


static func needs_player(code: String) -> bool:
	return code in ["habeas_corpus", "denuncia_anonima", "mao_boba", "pendurou_no_bar", "puxada_de_tapete"]


## Boosts go on one's own street, sabotage on somebody else's.
static func wants_own_street(code: String) -> bool:
	return code in ["propaganda", "hype_no_bairro"]


static func wants_free_street(code: String) -> bool:
	return code == "carona_vip"
