class_name Lines
extends RefCounted
## What the characters shout. Three strengths, chosen on each computer: 0 clean, 1 light, 2 raw.
## Two short blocks per line, because they become lettering. Never used in contracts or errors.

const CLEAN := 0
const LIGHT := 1
const RAW := 2

const TAX := &"pays_tax"

## Occasion, then strength, then options.
const SAID: Dictionary[StringName, Array] = {
	&"outbid": [
		["MAS|COMO?!", "TÁ DE|BRINCADEIRA?", "DE|NOVO?!"],
		["PUTZ,|CARA!", "AH,|QUAL É?!", "EU NÃO|CREIO!"],
		["PUTA|MERDA!", "QUE PORRA|É ESSA?!", "CACETE,|DE NOVO?!"]],
	&"covers": [
		["EU|CUBRO!", "ESPERA,|EU PAGO MAIS!", "PASSA|PRA CÁ!"],
		["EU|CUBRO!", "SEGURA|ESSA!", "NEM|VEM!"],
		["EU CUBRO|ESSA PORRA!", "SEGURA|ESSA MERDA!", "SAI|FORA!"]],
	&"refuses": [
		["NEM|SONHANDO!", "VOLTA|AMANHÃ!", "TENTA|OUTRA!"],
		["NEM|FERRANDO!", "CÊ TÁ|LOUCO?", "VAI|DORMIR!"],
		["NEM|FODENDO!", "VAI|TE CATAR!", "TÁ|CHAPADO?!"]],
	&"was_refused": [
		["SÉRIO|ISSO?", "EU SÓ|TENTEI…", "TÁ|BOM…"],
		["AH,|PARA!", "QUE|MÃO DE VACA!", "PÔ,|CARA…"],
		["AH,|VAI SE LASCAR!", "FILHO|DA MÃE!", "QUE|PORRE!"]],
	&"buys": [
		["É|MINHA!", "FECHOU!|É MINHA!", "CHAVE|NA MÃO!"],
		["É MINHA,|OTÁRIO!", "CHUPA|ESSA!", "TOMA!|É MINHA!"],
		["É MINHA,|CARALHO!", "CHUPA,|CAMBADA!", "PORRA,|FECHOU!"]],
	&"sells": [
		["NEGÓCIO|FECHADO!", "BOA|SORTE LÁ…", "FAÇA|BOM USO!"],
		["CAIU|QUE NEM PATO!", "VENDI|E CORRI!", "PROBLEMA|SEU AGORA!"],
		["SE|FERROU!", "VENDI|ESSA BOMBA!", "ENGOLE|ESSA!"]],
	&"pays_rent": [
		["VOU|A PÉ.", "É UM|ASSALTO!", "SÓ|PASSEI AQUI!"],
		["LÁ SE FOI|A GRANA.", "QUE|FACADA!", "ISSO É|RESGATE?"],
		["CARALHO,|ERA SÓ UMA RUA!", "QUE|ROUBO, PORRA!", "ME|FUDI!"]],
	# The only occasion where everybody says the same thing, own voice or not.
	TAX: [
		["FAZ|O L!", "FAZ O L|E PAGA!", "FEZ O L?|AGORA PAGA!", "TODO MUNDO|FAZENDO O L!"],
		["FAZ O L,|OTÁRIO!", "FAZ O L!|CADÊ A PICANHA?", "FEZ O L?|SE LASCOU!"],
		["FAZ O L,|PORRA!", "FAZ O L|AGORA, CARALHO!", "FEZ O L?|SE FODEU!"]],
	&"gets_rent": [
		["CAIU|AQUI!", "VOLTE|SEMPRE!", "ACEITO|PIX!"],
		["PINGOU|NA CONTA!", "PASSA|A GRANA!", "OBRIGADO,|TROUXA!"],
		["PAGA,|DESGRAÇA!", "PASSA|A PORRA DA GRANA!", "VEM NI|MIM, CARALHO!"]],
	&"in_debt": [
		["DEU|RUIM…", "ALGUÉM|ME AJUDA?", "TÔ|LISO!"],
		["TÔ|FERRADO!", "ME LASQUEI|BONITO!", "SUJOU|GERAL!"],
		["FODEU|TUDO!", "TÔ|FUDIDO!", "PUTA QUE|PARIU…"]],
	&"rescued": [
		["TÔ|VIVO!", "POR UM|TRIZ!", "RESPIREI!|UFA!"],
		["QUE|SUFOCO!", "ESCAPEI|DESSA!", "VOLTEI|PRO JOGO!"],
		["PORRA,|EU VOLTEI!", "ESCAPEI,|CARALHO!", "AQUI NÃO,|PORRA!"]],
	&"attacked": [
		["QUEM|FEZ ISSO?!", "ISSO|NÃO VALE!", "VAI TER|VOLTA!"],
		["QUE|SACANAGEM!", "AH,|SAFADO!", "ME|AGUARDE!"],
		["QUE FILHA|DA PUTAGEM!", "VAI|SE FODER!", "AGORA É|GUERRA, PORRA!"]],
	&"attacks": [
		["SURPRESA!|HEHE.", "NÃO FOI|PESSOAL.", "SÓ UM|SUSTO!"],
		["TOMA|ESSA!", "SEGURA|O ROJÃO!", "FOI|SEM QUERER!"],
		["TOMA,|DESGRAÇADO!", "SE|FODEU!", "CHUPA|ESSA MANGA!"]],
	&"defends": [
		["HOJE|NÃO!", "TÁ NO|PAPEL!", "TENTA|OUTRA!"],
		["HOJE NÃO,|QUERIDO!", "AQUI|NÃO, MEU!", "BATEU|NA TRAVE!"],
		["HOJE NÃO,|PORRA!", "AQUI NÃO,|CARALHO!", "VAI|TOMAR BANHO!"]],
	&"jailed": [
		["EU SOU|INOCENTE!", "CHAMA MEU|ADVOGADO!", "FOI|ENGANO!"],
		["AH,|NÃO CREIO!", "LÁ|VOU EU…", "SUJOU|PRA MIM!"],
		["PUTA|QUE PARIU!", "ME PEGARAM,|PORRA!", "QUE|MERDA!"]],
	&"freed": [
		["LIBERDADE!|ENFIM!", "SAUDADE|DA RUA!", "TÔ|SOLTO!"],
		["SAÍ|DESSA!", "ME|SEGURA!", "VOLTEI,|TURMA!"],
		["TÔ SOLTO,|CARALHO!", "VOLTEI,|PORRA!", "CORRE|QUE EU SAÍ!"]],
	&"builds": [
		["SOBE|A LAJE!", "OLHA|QUE LINDA!", "VAI TER|OBRA!"],
		["BATE|O PREGO!", "SÓ|SUBINDO!", "AGORA|VAI!"],
		["SOBE|ESSA PORRA!", "FICOU|FODA!", "OLHA O|TAMANHO DISSO!"]],
	&"foreclosed": [
		["MINHA|RUA!", "ERA|TUDO MEU…", "DEVOLVE!|POR FAVOR!"],
		["LEVARAM|MINHA RUA!", "QUE|FRIEZA!", "ISSO|NÃO SE FAZ!"],
		["LEVARAM|MINHA RUA, PORRA!", "AGIOTA|DO CARALHO!", "QUE|DESGRAÇA!"]],
	&"bankrupt": [
		["JÁ|ERA!", "FOI BOM|ENQUANTO DUROU.", "ACABOU|O DINHEIRO."],
		["FALI|BONITO!", "ALGUÉM ME|DÁ CARONA?", "TCHAU,|TURMA!"],
		["FALI,|CARALHO!", "ACABOU|ESSA PORRA!", "FODEU|DE VEZ!"]],
	&"wins": [
		["SANTO ANDRÉ|É MINHA!"], ["SANTO ANDRÉ|É MINHA, CHORA!"], ["SANTO ANDRÉ|É MINHA, PORRA!"]],
}
## Tempers say some things their own way, whatever the strength.
const OWN: Dictionary[StringName, Dictionary] = {
	&"outbid": {Cast.Temper.CYNIC: "AH,|QUE FOFO.", Cast.Temper.DREAMY: "ERA|COMIGO?"},
	&"was_refused": {Cast.Temper.DRAMATIC: "MEU|CORAÇÃO!", Cast.Temper.DREAMY: "ISSO FOI|UM NÃO?"},
	&"pays_rent": {Cast.Temper.CYNIC: "GUARDA|DE LEMBRANÇA.", Cast.Temper.DREAMY: "QUE RUA|É ESSA?"},
	&"in_debt": {Cast.Temper.CYNIC: "DETALHE.|SÓ DETALHE.", Cast.Temper.DRAMATIC: "É O|MEU FIM!"},
	&"refuses": {Cast.Temper.CYNIC: "QUE|GRACINHA.", Cast.Temper.DRAMATIC: "JAMAIS!|JAMAIS!"},
	&"bankrupt": {Cast.Temper.CYNIC: "EU JÁ|IA SAIR.", Cast.Temper.DREAMY: "ACABOU|JÁ?"},
	&"wins": {Cast.Temper.DREAMY: "EU|GANHEI?!", Cast.Temper.CYNIC: "FOI|FÁCIL."},
}


## Small talk of the faces beside the board, one line each, at most about 26 letters. Same three
## strengths. The harder ones only say more: they add to the lines before them.
const TALK: Dictionary[StringName, Array] = {
	&"think": [["Deixa eu ver…", "Hmm…", "Calma, tô pensando."], ["Peraí, tô calculando.", "É agora ou nunca…"], ["Peraí, porra, tô pensando."]],
	&"hurry": [["Hoje ainda?", "Bora, sua vez!", "Quer uma cadeira?", "O sinal abriu!"], ["Dormiu aí, foi?", "Joga logo, meu!", "Tá esperando o trem?"], ["Joga logo, caramba!", "Anda, desgraça!"]],
	&"excuse": [["Já vou, já vou!", "Pressa pra quê?", "Gênio não se apressa."], ["Me deixa, chato!", "Tá com pressa? Vende!"], ["Não enche o saco!"]],
	&"bored": [["Que demora…", "Vou pegar um café.", "Alguém tem baralho?"], ["Dá tempo de um pastel.", "Criei raiz aqui.", "Me acorda na minha vez."], ["Que porre de espera…"]],
	&"provoke": [["Essa rua vai ser minha.", "Tá com medo de mim?", "Já escolhi sua rua.", "Você joga bem. Pra perder."], ["Vai chorar no fim?", "Teu dinheiro já é meu.", "Cê é ruim nisso, hein?"], ["Vou te deixar liso, otário."]],
	&"reply": [["Vai sonhando!", "Veremos.", "Fala menos, joga mais."], ["Tá se achando, né?", "Papo furado!", "Senta lá!"], ["Vai te catar!"]],
	&"mock": [["Ui, essa doeu.", "Força, guerreiro!", "Quer um lencinho?"], ["Chora mais alto!", "Eu avisei, hein?", "Que fase, amigo…"], ["Se ferrou bonito!"]],
}


static func banter(kind: StringName, character: int, salt: int) -> String:
	if Voices.has(character):
		var own := Voices.talk(character, kind, Preferences.language)
		return own[absi(salt) % own.size()]
	var options: Array = []
	for strength: int in clampi(Preferences.language, CLEAN, RAW) + 1:
		options.append_array(TALK[kind][strength])
	return options[absi(salt) % options.size()]


## `salt` comes from the event, so the same event always gets the same line here.
static func pick(occasion: StringName, character: int, strength: int, salt: int) -> Array[String]:
	var is_own := Voices.has(character) and occasion != TAX
	var options: Array = Voices.said(character, occasion, strength) if is_own else SAID[occasion][clampi(strength, CLEAN, RAW)]
	var text: String = options[absi(salt) % options.size()]
	if absi(salt) % 3 == 0 and not is_own:
		text = OWN.get(occasion, {}).get(Cast.temper(character), text)
	var blocks: Array[String] = []
	blocks.assign(text.split("|"))
	return blocks
