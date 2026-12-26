class_name Voices
extends RefCounted
## How each of the secret cast talks. Whoever has a voice here never uses the common lines of
## Lines. Every occasion and every kind of small talk has three lists: what may always be said,
## what is only for who chose light words and what is only for the raw ones.
##
## A shout has two short blocks, because it becomes lettering. Small talk has one line of at most
## MOST_TALK letters. DevTour checks that nothing is missing or too long.

const MOST_BLOCK := 20
const MOST_TALK := 26

const SAID: Dictionary[String, Dictionary] = {
	# Sweet, clumsy and always with a school bag.
	"vitor": {
		&"outbid": [["CARACA,|JÁ?!", "EITA,|PERDI A VEZ!"], ["MANO,|QUE ISSO?!"], ["PUTA MERDA,|MANO!"]],
		&"covers": [["DESCULPA,|EU PAGO MAIS!", "POSSO|COBRIR?"], ["FOI MAL,|É MINHA!"], ["FOI MAL, PORRA,|É MINHA!"]],
		&"refuses": [["AH… NÃO.|DESCULPA!", "MINHA MÃE|NÃO DEIXA."], ["NEM PELO|LANCHE!"], ["NEM FODENDO.|FOI MAL!"]],
		&"was_refused": [["TÁ BOM…|SEM PROBLEMA.", "EU JÁ|ESPERAVA."], ["NEM COM|POR FAVOR?"], ["PORRA,|EU FUI EDUCADO!"]],
		&"buys": [["CARACA,|É MINHA?!", "COUBE|NA MOCHILA!"], ["MÃE,|COMPREI UMA RUA!"], ["CARALHO,|EU CONSEGUI!"]],
		&"sells": [["CUIDA|BEM DELA!", "TÁ COM|NOTA FISCAL!"], ["JÁ TAVA|PESANDO!"], ["LEVA ESSA|MERDA PESADA!"]],
		&"pays_rent": [["ERA O DINHEIRO|DO LANCHE!", "ACEITA|VALE-REFEIÇÃO?"], ["LÁ SE VAI|MEU MILKSHAKE."], ["CARALHO,|MEU LANCHE!"]],
		&"gets_rent": [["SÉRIO?|PRA MIM?", "OBRIGADO,|VOLTE SEMPRE!"], ["PAGOU MEU|MILKSHAKE!"], ["PORRA,|CHOVEU GRANA!"]],
		&"in_debt": [["ALGUÉM TEM|DOIS REAIS?", "ESQUECI|A CARTEIRA."], ["SÓ TENHO O|PASSE ESCOLAR!"], ["FUDEU,|MANO!"]],
		&"rescued": [["UFA!|VALEU, GENTE!", "PASSEI|RASPANDO!"], ["NOTA CINCO|E PASSEI!"], ["PASSEI,|CARALHO!"]],
		&"attacked": [["EI!|EU TAVA QUIETO!", "O QUE|EU FIZ?!"], ["VOU CONTAR|PRA TODO MUNDO!"], ["PÔ, SACANAGEM|DO CARALHO!"]],
		&"attacks": [["DESCULPA|DESDE JÁ!", "ESCAPOU|DA MINHA MÃO!"], ["OPS!|FOI SEM QUERER?"], ["SE FODEU!|DESCULPA!"]],
		&"defends": [["EU TROUXE|GUARDA-CHUVA!", "TINHA UM|NA MOCHILA!"], ["AQUI TEM|DE TUDO!"], ["AQUI NÃO,|PORRA! FOI MAL!"]],
		&"jailed": [["MAS EU|SÓ PERGUNTEI!", "POSSO LEVAR|A MOCHILA?"], ["VOU PERDER|A PROVA!"], ["PUTA MERDA,|MINHA MÃE!"]],
		&"freed": [["LIBERARAM|O RECREIO!", "EU JÁ|POSSO IR?"], ["TEMPO LIVRE,|GALERA!"], ["LIVRE,|CARALHO!"]],
		&"builds": [["FIZ COM|MANUAL E TUDO!", "OLHA, MÃE,|UM PRÉDIO!"], ["SOBROU UM|PARAFUSO…"], ["FICOU FODA,|MANO!"]],
		&"foreclosed": [["MAS EU|IA PAGAR!", "ERA MINHA|PRIMEIRA RUA…"], ["LEVARAM|ATÉ O LANCHE!"], ["LEVARAM|TUDO, PORRA!"]],
		&"bankrupt": [["FIQUEI|DE RECUPERAÇÃO.", "FOI LEGAL|JOGAR COM VOCÊS!"], ["SÓ SOBROU|A MOCHILA."], ["FALI, CARALHO.|DESCULPA."]],
		&"wins": [["EU?!|EU GANHEI?!"], ["TIREI DEZ|EM SANTO ANDRÉ!"], ["CARALHO,|EU GANHEI MESMO!"]],
	},
	# The gym is a religion, and the strawberry tart is the day off.
	"juninho": {
		&"outbid": [["MAIS UMA|SÉRIE?!", "TIROU DA|MINHA MÃO!"], ["QUEBROU|MINHA SÉRIE!"], ["PUTA QUE PARIU,|MONSTRO!"]],
		&"covers": [["BOTA MAIS|PESO!", "EU AGUENTO|MAIS!"], ["AUMENTA|A CARGA!"], ["BOTA PESO|NESSA PORRA!"]],
		&"refuses": [["HOJE NÃO,|FRANGO!", "ESSA NÃO|SAI DAQUI!"], ["NEM COM|WHEY GRÁTIS!"], ["NEM FODENDO,|FRANGO!"]],
		&"was_refused": [["BELEZA,|DESCANSO.", "VOLTO NA|PRÓXIMA SÉRIE."], ["FALHOU|A REPETIÇÃO."], ["AH, VAI|SE LASCAR!"]],
		&"buys": [["TÁ SAINDO|DA JAULA!", "MAIS UMA|PRO SHAPE!"], ["É MINHA,|MONSTRO!"], ["É MINHA,|PORRA! BORA!"]],
		&"sells": [["LEVA! JÁ|TREINEI NELA.", "SEM DOR,|SEM LUCRO!"], ["VENDI O|PESO MORTO!"], ["TOMA ESSA|BOMBA, PORRA!"]],
		&"pays_rent": [["ERA O DINHEIRO|DO WHEY!", "DOEU MAIS|QUE PERNA!"], ["DIA DE|PAGAR PERNA!"], ["DOEU,|CARALHO!"]],
		&"gets_rent": [["SEM DOR,|COM GANHO!", "PAGOU MINHA|TORTINHA!"], ["PINGOU|PROTEÍNA!"], ["PAGA, FRANGO|DO CARALHO!"]],
		&"in_debt": [["TREMEU|A PERNA!", "SOLTA A BARRA!|SOCORRO!"], ["SEM CARGA|NENHUMA!"], ["FUDEU,|MONSTRO!"]],
		&"rescued": [["MAIS UMA|REPETIÇÃO!", "VALEU PELA|AJUDA NA BARRA!"], ["VOLTEI|PRO TREINO!"], ["AQUI É FORÇA,|PORRA!"]],
		&"attacked": [["PELAS COSTAS|NÃO VALE!", "QUEM MEXEU|NO MEU PESO?"], ["AGORA EU|FIQUEI GRANDE!"], ["VEM NA MÃO,|CARALHO!"]],
		&"attacks": [["SEGURA|ESSE PESO!", "SÓ UM|AQUECIMENTO!"], ["TOMA,|FRANGO!"], ["SEGURA ESSA|PORRA!"]],
		&"defends": [["ABDÔMEN|TRINCADO!", "NEM FEZ|CÓCEGAS!"], ["BATEU E|VOLTOU!"], ["AQUI É AÇO,|PORRA!"]],
		&"jailed": [["LÁ TEM|BARRA FIXA?", "E O MEU|TREINO DE HOJE?"], ["VOU SAIR|MAIOR!"], ["QUE MERDA,|HOJE ERA PEITO!"]],
		&"freed": [["SAIU|DA JAULA!", "PAGO,|BORA TREINAR!"], ["O MONSTRO|TÁ SOLTO!"], ["SAIU DA JAULA,|PORRA!"]],
		&"builds": [["SOBE ESSA|CARGA!", "PRÉDIO|HIPERTROFIADO!"], ["OLHA O SHAPE|DESSE PRÉDIO!"], ["OLHA O TAMANHO|DESSA PORRA!"]],
		&"foreclosed": [["PERDI|MASSA!", "LEVARAM|MEU HALTER!"], ["CATABOLIZEI|UMA RUA!"], ["LEVARAM MINHA|RUA, PORRA!"]],
		&"bankrupt": [["ZEREI|O SHAPE.", "ACABOU O|PRÉ-TREINO."], ["FALHA|TOTAL!"], ["ACABOU,|CARALHO!"]],
		&"wins": [["SANTO ANDRÉ|TÁ GRANDE!"], ["O MONSTRO|LEVOU TUDO!"], ["É CAMPEÃO,|PORRA! BORA!"]],
	},
	# A blazer over a T-shirt: contracts, commas and noodles.
	"lucas": {
		&"outbid": [["COM|LICENÇA?!", "ISSO É|DESELEGANTE."], ["AUDÁCIA|DA PESSOA."], ["QUE PORRA|É ESSA, MEU CARO?"]],
		&"covers": [["PERMITA-ME|COBRIR.", "CORRIGINDO:|EU PAGO MAIS."], ["SEGURA|MEU HASHI."], ["SEGURA MEU|LÁMEN, PORRA!"]],
		&"refuses": [["AGRADEÇO.|MAS NÃO.", "PROPOSTA|INDEFERIDA."], ["LI E|DEI RISADA."], ["NÃO, PORRA.|ATENCIOSAMENTE."]],
		&"was_refused": [["VOU|RECORRER.", "ANOTEI|SEU NOME."], ["FALTA DE|VISÃO, A SUA."], ["QUE FALTA DE|VISÃO, CARALHO."]],
		&"buys": [["TECNICAMENTE,|É MINHA.", "ASSINADO E|CARIMBADO."], ["FECHEI ANTES|DO LÁMEN!"], ["É MINHA,|CARALHO. GRATO."]],
		&"sells": [["FOI UM|PRAZER.", "LEIA AS|LETRAS MIÚDAS."], ["VOCÊ NÃO LEU|O CONTRATO."], ["SE FODEU NA|CLÁUSULA SETE."]],
		&"pays_rent": [["VOU QUERER|RECIBO.", "ISSO É|DEDUTÍVEL?"], ["ASSALTO COM|NOTA FISCAL."], ["QUE ROUBO|DO CARALHO."]],
		&"gets_rent": [["CONFORME|COMBINADO.", "PIX OU|BOLETO?"], ["JUROS SÃO|POESIA."], ["PAGA E NÃO|ENCHE, PORRA."]],
		&"in_debt": [["UM PEQUENO|IMPREVISTO.", "PODEMOS|PARCELAR?"], ["FLUXO DE CAIXA:|NENHUM."], ["TECNICAMENTE,|FUDEU."]],
		&"rescued": [["EU TINHA|UM PLANO.", "TUDO|SOB CONTROLE."], ["RECUPERAÇÃO|JUDICIAL!"], ["VOLTEI. ONDE|PAREI, PORRA?"]],
		&"attacked": [["MEUS ADVOGADOS|VÃO LIGAR.", "ISSO FOI|PESSOAL?"], ["SUJOU MEU|BLAZER!"], ["MEU BLAZER,|FILHO DA MÃE!"]],
		&"attacks": [["NADA|PESSOAL.", "É SÓ|NEGÓCIO."], ["COM OS MEUS|CUMPRIMENTOS."], ["COM CARINHO:|SE FODA."]],
		&"defends": [["ARTIGO|SEGUNDO: NÃO.", "EU LI O|REGULAMENTO."], ["PREVISTO EM|CONTRATO."], ["TÁ ESCRITO:|NÃO, PORRA."]],
		&"jailed": [["EXIJO MEU|ADVOGADO.", "A CELA TEM|TOMADA?"], ["ISSO É UM|MAL-ENTENDIDO."], ["QUE MERDA|JURÍDICA."]],
		&"freed": [["HABEAS|CORPUS.", "PROVEI MEU|PONTO."], ["COM DIREITO|A LÁMEN."], ["LIVRE, PORRA.|COMO PREVISTO."]],
		&"builds": [["UM ACRÉSCIMO|ELEGANTE.", "VALORIZOU|O ENTORNO."], ["ARQUITETURA,|MEU CARO."], ["FICOU FODA.|MODÉSTIA À PARTE."]],
		&"foreclosed": [["ISSO CABE|RECURSO.", "EU ASSINEI|ISSO?"], ["ERREI NA|VÍRGULA."], ["VÍRGULA|FILHA DA PUTA!"]],
		&"bankrupt": [["ENCERRO MINHA|PARTICIPAÇÃO.", "DECLARO|SILÊNCIO."], ["SOBROU|O BLAZER."], ["FALI, CARALHO.|COM ELEGÂNCIA."]],
		&"wins": [["CONFORME|A PLANILHA."], ["SANTO ANDRÉ?|JÁ ASSINEI."], ["EU AVISEI,|PORRA. EM ATA."]],
	},
	# Everything is love, betrayal and prime time television.
	"baiano": {
		&"outbid": [["OXE,|ME TROCOU?!", "E O NOSSO|AMOR?!"], ["TRAIÇÃO|À LUZ DO DIA!"], ["OXE, QUE|PORRA É ESSA?!"]],
		&"covers": [["POR AMOR,|EU CUBRO!", "ELA É|PRA CASAR!"], ["NINGUÉM TOCA|NO MEU AMOR!"], ["EU CUBRO,|PORRA, É AMOR!"]],
		&"refuses": [["MEU CORAÇÃO|DIZ NÃO.", "TÔ ME|GUARDANDO."], ["NEM COM|SERENATA!"], ["OXE, NEM|A PAU, PORRA!"]],
		&"was_refused": [["MAIS UM|NÃO NA VIDA.", "DÓI. MAS|EU ENTENDO."], ["PARTIU MEU|CORAÇÃO, VIU?"], ["VÁ SE LASCAR,|MEU AMOR!"]],
		&"buys": [["OXE,|ME APAIXONEI!", "FOI AMOR|À PRIMEIRA RUA!"], ["É BARRIL|DOBRADO!"], ["É MINHA, PORRA,|PRA CASAR!"]],
		&"sells": [["SEJA FELIZ|SEM MIM.", "CUIDA DELA|POR MIM."], ["O AMOR|ACABOU."], ["LEVA ESSA|INGRATA, PORRA!"]],
		&"pays_rent": [["O AMOR|CUSTA CARO.", "VIXE,|FUI USADO!"], ["PAGUEI E NEM|GANHEI UM BEIJO."], ["VIXE,|QUE FACADA, PORRA!"]],
		&"gets_rent": [["VOCÊ|VOLTOU!", "EU SABIA QUE|ERA RECÍPROCO."], ["VISITA QUE|PAGA É LINDA!"], ["PAGUE, AMOR|DO CARALHO!"]],
		&"in_debt": [["POBRE E|SOLTEIRO…", "VIXE,|MAINHA!"], ["É BARRIL,|VIU?"], ["FUDEU,|MAINHA!"]],
		&"rescued": [["O AMOR|ME SALVOU!", "AINDA BATE|UM CORAÇÃO!"], ["CAPÍTULO|NOVO!"], ["VOLTEI, PORRA,|MAIS LINDO!"]],
		&"attacked": [["LOGO|VOCÊ?!", "ISSO FOI|NO CORAÇÃO!"], ["PUNHALADA|DE NOVELA!"], ["OXE, SEU|DESGRAÇADO!"]],
		&"attacks": [["VINGANÇA|DE AMOR.", "ISSO É|CIÚME."], ["SEGURA ESSE|BARRIL!"], ["TOMA, INGRATO|DA PORRA!"]],
		&"defends": [["CORAÇÃO|BLINDADO!", "HOJE EU|NÃO SOFRO!"], ["SE PLANTE,|RAPAZ!"], ["SE PLANTE,|PORRA!"]],
		&"jailed": [["ME ESPERA,|AMOR!", "VOU ESCREVER|CARTAS."], ["PRESO POR|AMAR DEMAIS!"], ["QUE PORRA DE|DESTINO É ESSE?"]],
		&"freed": [["ELA ME|ESPEROU?", "VOLTEI|PRA VOCÊ!"], ["SOLTO E|SOLTEIRO!"], ["SOLTO, PORRA!|CADÊ ELA?"]],
		&"builds": [["NOSSO|NINHO!", "COM VARANDA|PRA NÓS DOIS."], ["FICOU MASSA|DEMAIS!"], ["FICOU MASSA|PRA CARALHO!"]],
		&"foreclosed": [["LEVARAM|MEU AMOR!", "ERA A NOSSA|RUA…"], ["CENA FINAL|SEM BEIJO."], ["DEVOLVE MEU|AMOR, PORRA!"]],
		&"bankrupt": [["FIM DO|CAPÍTULO.", "AMEI DEMAIS|E GASTEI MAIS."], ["SÓ SOBROU|A TELEVISÃO."], ["TOCA A TRILHA,|PORRA. ACABOU."]],
		&"wins": [["E FORAM|FELIZES!"], ["SANTO ANDRÉ|CASOU COMIGO!"], ["ELA DISSE SIM,|PORRA!"]],
	},
	# Few words, all of them loud.
	"suzu": {
		&"outbid": [["SAIU|DO TOM.", "QUEM CORTOU|O SOM?"], ["PERDI|O COMPASSO."], ["QUEM CORTOU|O SOM, PORRA?"]],
		&"covers": [["AUMENTA|O VOLUME.", "ENTRA|O SOLO."], ["AGORA É|NO TALO."], ["NO TALO,|PORRA."]],
		&"refuses": [["SEM|BIS.", "NÃO TOCO|ESSA."], ["PEDIDO|NEGADO."], ["NÃO TOCO|ESSA MERDA."]],
		&"was_refused": [["PLATEIA|DIFÍCIL.", "OK.|PRÓXIMA."], ["PÚBLICO SEM|OUVIDO."], ["VAI TOMAR|NO COMPASSO."]],
		&"buys": [["SOLTA|O SOM.", "ENTROU NO|REPERTÓRIO."], ["MAIS UM|HIT."], ["PUTA|HIT."]],
		&"sells": [["ESSA EU|JÁ TOQUEI.", "VIROU|COVER."], ["DIREITOS|VENDIDOS."], ["FAZ BARULHO|COM ESSA PORRA."]],
		&"pays_rent": [["COUVERT|CARO.", "E NEM TEVE|SHOW."], ["INGRESSO DE|CAMBISTA."], ["CARO PRA|CARALHO."]],
		&"gets_rent": [["OBRIGADO,|PLATEIA.", "COUVERT|ARTÍSTICO."], ["CASA|CHEIA."], ["PAGA O SHOW,|PORRA."]],
		&"in_debt": [["SILÊNCIO|NO PALCO.", "ARREBENTOU|A CORDA."], ["VENDO|A GUITARRA?"], ["FODEU|O SHOW."]],
		&"rescued": [["VOLTOU|O SOM.", "TEVE|BIS."], ["SEGUNDO|ATO."], ["BIS,|PORRA."]],
		&"attacked": [["QUEM JOGOU|ISSO?", "NO MEIO|DO SOLO?"], ["PAROU O SHOW.|QUEM FOI?"], ["NO MEU SOLO,|CARALHO?!"]],
		&"attacks": [["ISSO É|MICROFONIA.", "SENTE|O GRAVE."], ["ESTOURA|A CAIXA."], ["SENTE O GRAVE,|PORRA."]],
		&"defends": [["PALCO|FECHADO.", "MEU SOM|ABAFA."], ["SEGURANÇA,|LEVA."], ["SAI DO MEU|PALCO, PORRA."]],
		&"jailed": [["VAI DAR|MÚSICA BOA.", "PARADA|TÉCNICA."], ["DISCO AO VIVO|NA CADEIA."], ["QUE MERDA|DE TURNÊ."]],
		&"freed": [["VOLTEI|EM TURNÊ.", "ACENDE|A LUZ."], ["MÚSICA|NOVA."], ["VOLTEI, PORRA.|SOLTA O SOM."]],
		&"builds": [["SUBIU|O PALCO.", "ACÚSTICA|BOA."], ["AGORA CABE|A BATERIA."], ["PALCO|FODA."]],
		&"foreclosed": [["LEVARAM O|AMPLIFICADOR.", "CORTARAM|A LUZ."], ["ERA MINHA|GARAGEM."], ["LEVARAM MEU|PALCO, PORRA."]],
		&"bankrupt": [["ACABOU|A TURNÊ.", "ÚLTIMA|MÚSICA."], ["SÓ VOZ|E VIOLÃO."], ["FIM DE SHOW,|CARALHO."]],
		&"wins": [["BOA NOITE,|SANTO ANDRÉ."], ["DISCO|DE OURO."], ["BOA NOITE, PORRA!|SANTO ANDRÉ!"]],
	},
	# Every purchase is a final.
	"matheus": {
		&"outbid": [["PERDI|NO REBOTE!", "ISSO TEM|QUE TER VAR!"], ["JUIZ|LADRÃO!"], ["FALTA,|CARALHO!"]],
		&"covers": [["ROUBEI|A BOLA!", "EU CUBRO|ESSA ÁREA!"], ["PASSA PRO|CAMISA DEZ!"], ["ESSA BOLA É|MINHA, PORRA!"]],
		&"refuses": [["BATEU|NA ZAGA!", "AQUI NINGUÉM|PASSA."], ["CARTÃO|PRA VOCÊ!"], ["AQUI NÃO,|CARALHO!"]],
		&"was_refused": [["NA|TRAVE…", "TEM O JOGO|DE VOLTA."], ["JOGADA|ENSAIADA, NÉ?"], ["NA TRAVE,|PORRA!"]],
		&"buys": [["GOL!|É MINHA!", "MAIS TRÊS|PONTOS!"], ["RESPEITA|O CAMPEÃO!"], ["GOL,|CARALHO!"]],
		&"sells": [["CONTRATO|RESCINDIDO.", "BOA SORTE|NA SÉRIE B."], ["VENDI O|PERNA DE PAU!"], ["LEVA ESSE|BONDE, PORRA!"]],
		&"pays_rent": [["FOI GOL|CONTRA.", "PERDI|FORA DE CASA."], ["INGRESSO|SUPERFATURADO!"], ["GOL CONTRA,|CARALHO!"]],
		&"gets_rent": [["MANDO|DE CAMPO!", "AQUI É|MINHA CASA!"], ["VISITANTE|PAGA DOBRADO!"], ["PAGA E VAZA,|PORRA!"]],
		&"in_debt": [["ZONA DE|REBAIXAMENTO!", "PEDE TEMPO,|PROFESSOR!"], ["TÔ NO|SUFOCO!"], ["FUDEU,|PROFESSOR!"]],
		&"rescued": [["NOS|ACRÉSCIMOS!", "VIRADA|HISTÓRICA!"], ["O GIGANTE|ACORDOU!"], ["VIRAMOS,|PORRA!"]],
		&"attacked": [["É PÊNALTI,|JUIZ!", "CARRINHO|POR TRÁS!"], ["VAI TER|REVANCHE!"], ["EXPULSA ESSE|FILHO DA MÃE!"]],
		&"attacks": [["SAI|JOGANDO!", "OLHA O|CONTRA-ATAQUE!"], ["CANETA|EM VOCÊ!"], ["TOMA ESSA|CANETA, PORRA!"]],
		&"defends": [["DEFENDEU|O GOLEIRO!", "CORTOU|A ZAGA!"], ["PEGOU NO|ÂNGULO!"], ["PEGUEI,|CARALHO!"]],
		&"jailed": [["CARTÃO|VERMELHO?!", "SUSPENSO|POR QUÊ?"], ["O JUIZ TÁ|COMPRADO!"], ["JUIZ FILHO|DA PUTA!"]],
		&"freed": [["VOLTEI PRO|TIME TITULAR!", "CUMPRI|A SUSPENSÃO!"], ["O CAPITÃO|VOLTOU!"], ["VOLTEI,|PORRA! AQUECE!"]],
		&"builds": [["SUBIU A|ARQUIBANCADA!", "É O MEU|ESTÁDIO!"], ["LOTA O|CALDEIRÃO!"], ["CALDEIRÃO|DO CARALHO!"]],
		&"foreclosed": [["PERDEMOS|O MANDO.", "LEVARAM|A TAÇA!"], ["ISSO É|TAPETÃO!"], ["TAPETÃO|DO CARALHO!"]],
		&"bankrupt": [["FUI|REBAIXADO.", "ANO QUE VEM|TEM MAIS."], ["PENDUREI|A CHUTEIRA."], ["REBAIXADO,|CARALHO!"]],
		&"wins": [["É|CAMPEÃO!"], ["A TAÇA|FICA EM CASA!"], ["É CAMPEÃO,|CARALHO!"]],
	},
	# King by the grace of the French fries. Nobody knows the rules of his game.
	"chines": {
		&"outbid": [["MINHA|BATATA!", "EU TAVA|MASTIGANDO!"], ["NÃO TIRA DO|MEU PRATO!"], ["MINHA BATATA,|PORRA!"]],
		&"covers": [["TROCO POR|DUAS BATATAS!", "TÔ|COM FOME!"], ["O REI|DECIDIU!"], ["O REI MANDA|NESSA PORRA!"]],
		&"refuses": [["SÓ SE TIVER|MOLHO.", "O REI|NÃO QUER."], ["NÃO DIVIDO|LANCHE!"], ["NÃO DIVIDO|PORRA NENHUMA!"]],
		&"was_refused": [["NEM UMA|MORDIDINHA?", "TÁ.|TEM COMIDA?"], ["MAGOOU|O REI."], ["ENTÃO ENFIA|NO MOLHO!"]],
		&"buys": [["É MINHA!|TEM COZINHA?", "EMBRULHA|PRA VIAGEM!"], ["O REINO|CRESCEU!"], ["É DO REI,|CARALHO!"]],
		&"sells": [["LEVA COM|REFRI GRANDE!", "JÁ LAMBI|ESSA."], ["TAVA FORA|DA VALIDADE!"], ["TAVA PODRE|ESSA PORRA!"]],
		&"pays_rent": [["SÓ ENTREI|PELO CHEIRO.", "ACEITA|BATATA FRIA?"], ["CARO E|SEM SAL!"], ["CARO, PORRA,|E SEM SAL!"]],
		&"gets_rent": [["IMPOSTO|DA BATATA!", "PAGA EM|COMIDA!"], ["O POVO|ALIMENTA O REI!"], ["PAGA O REI,|PORRA!"]],
		&"in_debt": [["COMI|O DINHEIRO.", "ALGUÉM DIVIDE|O LANCHE?"], ["A COROA|MURCHOU!"], ["COMI TUDO,|FUDEU!"]],
		&"rescued": [["ACHEI UMA NO|FUNDO DO SACO!", "TEM BATATA|DE NOVO!"], ["O REI|VOLTOU!"], ["O REI VOLTOU,|CARALHO!"]],
		&"attacked": [["DERRUBARAM|MEU LANCHE!", "QUEM MEXEU|NO MOLHO?"], ["ISSO DÁ|GUERRA!"], ["MEU LANCHE,|FILHO DA MÃE!"]],
		&"attacks": [["GUERRA|DE COMIDA!", "FUI EU.|HEHE."], ["TOMA|KETCHUP!"], ["TOMA MOLHO,|DESGRAÇA!"]],
		&"defends": [["ESCUDO DE|GERGELIM!", "A COROA|ME PROTEGE!"], ["O REI|É IMORTAL!"], ["NO REI NÃO,|PORRA!"]],
		&"jailed": [["QUE HORAS|É O ALMOÇO?", "PODE|REPETIR?"], ["PRENDERAM|O REI!"], ["PRENDERAM O|REI, CARALHO!"]],
		&"freed": [["ONDE TEM|LANCHE?", "EU CAVEI|COM A COLHER!"], ["ABRAM ALAS|PARA O REI!"], ["O REI TÁ SOLTO,|PORRA!"]],
		&"builds": [["MEU CASTELO|DE BATATA!", "SÓ FALTA|A FRITADEIRA!"], ["MAIS UMA|LANCHONETE!"], ["CASTELO|FODA!"]],
		&"foreclosed": [["LEVARAM A|FRITADEIRA!", "GOLPE|DE ESTADO!"], ["CAIU A|MONARQUIA!"], ["GOLPE DE ESTADO,|PORRA!"]],
		&"bankrupt": [["ACABOU|A BATATA.", "VOU MORAR|NA LANCHONETE."], ["REI|SEM REINO."], ["CABÔ A BATATA,|CARALHO!"]],
		&"wins": [["EU NEM TAVA|JOGANDO!"], ["CURVEM-SE AO|REI DA BATATA!"], ["CURVEM-SE,|PORRA!"]],
	},
	# A heart of stone and one good side. Both, in fact.
	"stone": {
		&"outbid": [["CORTOU|MINHA FOTO!", "NO MEU|CLOSE?!"], ["QUE FALTA|DE BELEZA."], ["NO MEU CLOSE,|PORRA?!"]],
		&"covers": [["MEU ÂNGULO|VALE MAIS.", "PAGO|PELA VISTA."], ["EU FICO|MELHOR NELA."], ["SAI DO MEU|CLOSE, CARALHO."]],
		&"refuses": [["NÃO FAZ|MEU TIPO.", "CORAÇÃO|DE PEDRA."], ["SOU BONITO|DEMAIS PRA ISSO."], ["NEM FODENDO,|MEU BEM."]],
		&"was_refused": [["ISSO NUNCA|ME ACONTECE.", "DEVE SER|A LUZ."], ["PERDEU,|GATINHO."], ["AZAR O SEU,|PORRA."]],
		&"buys": [["PEGA O MEU|MELHOR LADO.", "COMBINOU|COM O TERNO."], ["POSTA|E MARCA."], ["LINDA, PORRA.|EU TAMBÉM."]],
		&"sells": [["JÁ TENHO|FOTO NELA.", "NÃO COMBINAVA|COMIGO."], ["FOI BOM|PRA VOCÊ."], ["LEVA. SOU|FODA SEM ELA."]],
		&"pays_rent": [["BELEZA|CUSTA CARO.", "NEM|TRINQUEI."], ["PERMUTA|NÃO ROLA?"], ["CARO, PORRA.|MAS LINDO."]],
		&"gets_rent": [["É PELA|VISTA.", "OLHAR|CUSTA."], ["COBRO ATÉ|A SELFIE."], ["PAGA PELA VISTA,|CARALHO."]],
		&"in_debt": [["PEDRA|NÃO CHORA.", "SEM FOTO,|POR FAVOR."], ["POBRE, MAS|FOTOGÊNICO."], ["FUDIDO,|MAS BONITO."]],
		&"rescued": [["A LUZ|VOLTOU.", "VOLTEI|MAIS BONITO."], ["ROLOU|A PEDRA."], ["PEDRA NÃO|QUEBRA, PORRA."]],
		&"attacked": [["NO ROSTO|NÃO!", "AMASSOU|O TERNO!"], ["VOCÊ TOCOU|NO CABELO?!"], ["NO CABELO NÃO,|CARALHO!"]],
		&"attacks": [["SORRIA|PRA FOTO.", "OLHA O|PASSARINHO."], ["SAIU TREMIDO,|HEIN?"], ["SORRI AGORA,|PORRA."]],
		&"defends": [["PEDRA|NÃO SENTE.", "BATEU|E LASCOU."], ["NEM BORROU|A FOTO."], ["AQUI É PEDRA,|PORRA."]],
		&"jailed": [["DE PERFIL|FICO MELHOR.", "ESSA LUZ|É HORRÍVEL."], ["FOTO DA FICHA:|PERFEITA."], ["QUE LUZ|DE MERDA."]],
		&"freed": [["SAUDADE|DE MIM?", "LIBERARAM|O CLOSE."], ["VOLTOU O|PAI DA FOTO."], ["VOLTEI, PORRA.|MAIS LINDO."]],
		&"builds": [["CENÁRIO|NOVO.", "ESPELHO EM|TODO ANDAR."], ["COBERTURA COM|VISTA PRA MIM."], ["FICOU FODA.|QUE NEM EU."]],
		&"foreclosed": [["LEVARAM|O ESPELHO!", "ISSO NÃO|É ESTÉTICO."], ["LASCOU|A PEDRA."], ["MEU ESPELHO,|PORRA!"]],
		&"bankrupt": [["BELEZA NÃO|PAGA CONTA.", "ÚLTIMA|SELFIE."], ["VIREI|CASCALHO."], ["VIREI CASCALHO,|CARALHO."]],
		&"wins": [["A FOTO JÁ|TAVA PRONTA."], ["SANTO ANDRÉ|SE APAIXONOU."], ["LINDO E CAMPEÃO,|PORRA."]],
	},
	# He wrote the game, and it shows.
	"tarcitani": {
		&"outbid": [["QUEM MEXEU|NO CÓDIGO?", "ISSO NÃO TAVA|NO ROTEIRO."], ["ACHEI|UM BUG."], ["QUE BUG|DO CARALHO."]],
		&"covers": [["CALMA.|EU CUBRO.", "ATUALIZANDO|O PREÇO."], ["NOVA VERSÃO:|MINHA."], ["MINHA, PORRA.|TÁ NO CÓDIGO."]],
		&"refuses": [["ACESSO|NEGADO.", "BEBE ÁGUA E|PENSA MELHOR."], ["ERRO 404:|INTERESSE."], ["NEGADO, PORRA.|REINICIA."]],
		&"was_refused": [["VAI PRO|MEU BACKLOG.", "RESPIRA…|TUDO BEM."], ["FEITO POR MIM,|CONTRA MIM."], ["EU FIZ ESSE|JOGO, CARALHO!"]],
		&"buys": [["COMPILOU|DE PRIMEIRA.", "SALVA|E FECHA."], ["FUI EU QUE|PROGRAMEI."], ["COMPILOU,|CARALHO!"]],
		&"sells": [["MIGRANDO|PRA VOCÊ.", "SEM SUPORTE|TÉCNICO."], ["VAI COM|BUG E TUDO."], ["O BUG AGORA|É SEU, PORRA."]],
		&"pays_rent": [["EU ESCREVI|ESSA REGRA…", "CALMA.|É SÓ DINHEIRO."], ["ISSO MUDA NO|PRÓXIMO UPDATE."], ["REGRA DE MERDA.|FUI EU QUE FIZ."]],
		&"gets_rent": [["FUNCIONA COMO|PROJETADO.", "OBRIGADO|POR TESTAR."], ["TESTE|APROVADO."], ["PAGA O DEV,|PORRA."]],
		&"in_debt": [["MEMÓRIA|INSUFICIENTE.", "RESPIRA.|BEBE ÁGUA."], ["TRAVOU|TUDO."], ["DEU TELA AZUL,|CARALHO."]],
		&"rescued": [["RESTAUREI|O BACKUP.", "PAZ|RESTAURADA."], ["REINICIEI E|FUNCIONOU."], ["BACKUP,|PORRA!"]],
		&"attacked": [["TIRARAM|MEU FONE!", "E A MINHA|PAZ?"], ["EU SEI ONDE|FICA O SEU SAVE."], ["SEU SAVE|JÁ ERA, PORRA."]],
		&"attacks": [["É SÓ UM|TESTE.", "LEIA AS NOTAS|DA VERSÃO."], ["PATCH|SURPRESA."], ["PATCH NA CARA,|PORRA."]],
		&"defends": [["TENHO|FIREWALL.", "NEM TIREI|O FONE."], ["EU PREVI|ESSE BUG."], ["FIREWALL,|CARALHO."]],
		&"jailed": [["MODO|AVIÃO.", "VOU MEDITAR|UM POUCO."], ["POR QUE EU|CRIEI ISSO?"], ["PRA QUE EU FIZ|CADEIA, PORRA?"]],
		&"freed": [["PAZ E|LIBERDADE.", "VOLTEI|ONLINE."], ["SAÍ PELO|CÓDIGO-FONTE."], ["TÔ ONLINE,|PORRA."]],
		&"builds": [["VERSÃO|DOIS PONTO ZERO.", "NOVO|RECURSO."], ["SUBIU PRA|PRODUÇÃO."], ["SUBIU LISO|PRA CARALHO."]],
		&"foreclosed": [["PERDI|O COMMIT.", "RESPIRA…|RESPIRA."], ["QUEM APROVOU|ISSO?"], ["QUEM APROVOU|ESSA MERDA?"]],
		&"bankrupt": [["ENCERRANDO|O PROCESSO.", "FOI UM|BOM TESTE."], ["PERDI NO MEU|PRÓPRIO JOGO."], ["PERDI NO MEU|JOGO, CARALHO!"]],
		&"wins": [["PAZ, AMOR|E SANTO ANDRÉ."], ["EU QUE FIZ,|EU QUE GANHEI."], ["MEU JOGO, PORRA!|MINHA CIDADE!"]],
	},
}

const TALK: Dictionary[String, Dictionary] = {
	"vitor": {
		&"think": [["Pera, deixa eu contar…", "Isso cai na prova?"], ["Mano, que difícil."], ["Caralho, e agora?"]],
		&"hurry": [["Sem pressa! Mas joga.", "Tá tudo bem aí?"], ["Mano, vai dar o sinal!"], []],
		&"excuse": [["Desculpa, tô lendo!", "Já vai, já vai!"], ["Tô procurando o dado!"], []],
		&"bored": [["Trouxe lição pra fazer.", "Alguém quer bala?"], ["Dormi em cima da mochila."], []],
		&"provoke": [["Eu vi um vídeo disso.", "Minha rua é bonita, né?"], ["Acho que tô ganhando…"], []],
		&"reply": [["Nossa, que grosso.", "Isso foi comigo?"], ["Fala isso pra minha mãe."], []],
		&"mock": [["Tá doendo? Quer gelo?", "Eu tenho band-aid!"], ["Eita, essa doeu em mim."], []],
	},
	"juninho": {
		&"think": [["Contando as anilhas…", "Descanso de 1 minuto."], ["Calma, tô entre séries."], []],
		&"hurry": [["Bora, monstro!", "Tá descansando demais!"], ["Joga, frango!"], ["Anda, frango do caralho!"]],
		&"excuse": [["Respeita o descanso!", "Tô aquecendo!"], ["Pressa é pra cardio."], []],
		&"bored": [["Fiz 30 flexões já.", "Dava pra treinar perna."], ["Vou comer um moranguinho."], []],
		&"provoke": [["Treina mais, vai.", "Essa rua tá sem shape."], ["Cê pula o dia de perna?"], []],
		&"reply": [["Fala isso no supino!", "Cresce e aparece."], ["Papo de frango!"], []],
		&"mock": [["Sem dor, sem ganho!", "Foi pesado, hein?"], ["Faltou proteína aí."], []],
	},
	"lucas": {
		&"think": [["Analisando as cláusulas…", "Permita-me refletir."], ["Isso exige um lámen."], []],
		&"hurry": [["O prazo venceu ontem.", "Consta em ata. Joga."], ["Meu lámen tá esfriando."], ["Joga, porra. Grato."]],
		&"excuse": [["Pressa é erro de cálculo.", "Estou fundamentando."], ["Quem corre assina errado."], []],
		&"bored": [["Poderia ser um e-mail.", "Já revisei o contrato."], ["Dá tempo de um lámen."], []],
		&"provoke": [["Seu plano tem um furo.", "Interessante. Errado."], ["Li sua estratégia. Ri."], []],
		&"reply": [["Discordo, com respeito.", "Cite a fonte."], ["Argumento fraco."], []],
		&"mock": [["Eu avisei por escrito.", "Lamentável. Próximo."], ["Faltou ler o rodapé."], []],
	},
	"baiano": {
		&"think": [["O coração diz sim…", "Oxe, e agora?"], ["Tô entre a razão e ela."], []],
		&"hurry": [["Cadê você, meu amor?", "Vai começar a novela!"], ["Oxe, dormiu foi?"], ["Bora, porra, me ame!"]],
		&"excuse": [["O amor não tem pressa.", "Tô sentindo a rua."], ["Se plante, vá!"], []],
		&"bored": [["Vou ligar pra ela…", "Perdi até a novela."], ["Já sofri três vezes aqui."], []],
		&"provoke": [["Essa rua me ama mais.", "Você já amou um lote?"], ["Vou roubar sua rua."], []],
		&"reply": [["Isso é ciúme.", "Oxe, me deixe!"], ["Fale menos e ame mais."], []],
		&"mock": [["Vixe, doeu em mim.", "Chora, faz bem."], ["Barril dobrado, viu?"], []],
	},
	"suzu": {
		&"think": [["Afinando…", "Deixa eu ouvir."], ["Procurando o tom."], []],
		&"hurry": [["Entra no tempo.", "Um, dois, três…"], ["Perdeu a deixa."], ["Entra, porra."]],
		&"excuse": [["Pausa também é música.", "Tô passando o som."], ["Artista atrasa."], []],
		&"bored": [["Compus duas já.", "Cadê o refrão?"], ["Esse solo tá longo."], []],
		&"provoke": [["Você desafina.", "Eu abro, você fecha."], ["Seu jogo é playback."], []],
		&"reply": [["Aumenta, não ouvi.", "Ruído."], ["Toca e depois fala."], []],
		&"mock": [["Vaia merecida.", "Caiu do palco."], ["Que nota triste."], []],
	},
	"matheus": {
		&"think": [["Estudando o adversário…", "Vou armar a jogada."], ["Professor, e agora?"], []],
		&"hurry": [["Para de fazer cera!", "Cobra logo!"], ["O juiz vai dar cartão!"], ["Joga, caralho!"]],
		&"excuse": [["Tô na estratégia.", "Bola parada é arte."], ["Deixa o craque pensar."], []],
		&"bored": [["Jogo truncado, hein?", "Cadê os acréscimos?"], ["Zero a zero feio."], []],
		&"provoke": [["Te ganho de virada.", "Seu time é reserva."], ["Vai ser goleada."], []],
		&"reply": [["Fala em campo!", "Tabela não mente."], ["Papo de rebaixado!"], []],
		&"mock": [["Toma, gol contra!", "Olé!"], ["Caiu pra série B."], []],
	},
	"chines": {
		&"think": [["…", "Qual delas tem lanche?"], ["Esqueci as regras."], []],
		&"hurry": [["Vai esfriar!", "Posso jogar por você?"], ["Tô comendo seu dado."], []],
		&"excuse": [["Tô mastigando!", "Já é minha vez?"], ["O rei joga quando quer."], []],
		&"bored": [["Alguém vai comer isso?", "Contei 412 batatas."], ["Comi uma peça. Foi mal."], []],
		&"provoke": [["Eu sei o que você comeu.", "Troca por um bolinho?"], ["Sua rua cheira a fritura."], []],
		&"reply": [["Quê?", "Tô ouvindo não."], ["Beija a coroa."], []],
		&"mock": [["Vai comer o quê agora?", "Hehehe."], ["Sobrou pra mim?"], []],
	},
	"stone": {
		&"think": [["Qual é o meu ângulo?", "Pedra também pensa."], ["Fazendo cara de mistério."], []],
		&"hurry": [["Minha luz tá acabando.", "Vai, eu envelheço bem."], ["Até a foto já carregou."], []],
		&"excuse": [["Perfeição leva tempo.", "Arrumando o cabelo."], ["Me olha enquanto espera."], []],
		&"bored": [["Tirei 40 selfies já.", "Nem pedra aguenta."], ["Vou dar close na parede."], []],
		&"provoke": [["Te deixo de fundo.", "Você pisca na foto."], ["Sua rua precisa de filtro."], []],
		&"reply": [["Sem filtro pra você.", "Rolou inveja aí?"], ["Fala com o meu story."], []],
		&"mock": [["Essa eu vou postar.", "Saiu tremido, hein?"], ["Nem filtro salva."], []],
	},
	"tarcitani": {
		&"think": [["Compilando…", "Respira. Pensa."], ["Lendo meu próprio código."], []],
		&"hurry": [["Tá carregando ainda?", "Bebe uma água e joga."], ["Vou pôr limite de tempo."], ["Destrava, porra."]],
		&"excuse": [["Tava de fone. Falou?", "Processando…"], ["Eu fiz o relógio, calma."], []],
		&"bored": [["Dava pra lançar um patch.", "Vou encher a garrafinha."], ["Esse turno precisa de fix."], []],
		&"provoke": [["Eu sei o final.", "Já testei te vencer."], ["Eu tenho o código-fonte."], []],
		&"reply": [["Paz, irmão.", "Abre um chamado."], ["Isso é bug seu."], []],
		&"mock": [["Não é bug, é recurso.", "Respira, vai passar."], ["Vou pôr isso no trailer."], []],
	},
}


## Whether that one has a way of talking of their own.
static func has(character: int) -> bool:
	return SAID.has(Cast.slug(character))


static func said(character: int, occasion: StringName, strength: int) -> Array[String]:
	return _allowed(SAID[Cast.slug(character)][occasion], strength)


static func talk(character: int, kind: StringName, strength: int) -> Array[String]:
	return _allowed(TALK[Cast.slug(character)][kind], strength)


## Light words add to the clean ones. The raw ones come alone when there is any, because whoever
## chose them asked for that, and they already need a rest between them. See Director.
static func _allowed(lists: Array, strength: int) -> Array[String]:
	var lines: Array[String] = []
	if strength >= Lines.RAW and not (lists[Lines.RAW] as Array).is_empty():
		lines.assign(lists[Lines.RAW])
		return lines
	for level: int in mini(strength, Lines.LIGHT) + 1:
		lines.append_array(lists[level])
	return lines


## Everything that is missing, too long or not in two blocks, for whoever is testing.
static func faults() -> Array[String]:
	var found: Array[String] = []
	for slug: String in SAID:
		for occasion: StringName in Lines.SAID:
			if occasion == Lines.TAX:
				continue
			for level: int in 3:
				var lines: Array = SAID[slug].get(occasion, [[], [], []])[level]
				if lines.is_empty():
					found.append("%s has nothing for %s at %d" % [slug, occasion, level])
				for line: String in lines:
					var blocks := line.split("|")
					if blocks.size() != 2 or Array(blocks).any(func(block: String) -> bool: return block.length() > MOST_BLOCK or block != block.to_upper()):
						found.append("%s: %s" % [slug, line])
		for kind: StringName in Lines.TALK:
			var lists: Array = TALK[slug].get(kind, [[], [], []])
			if (lists[0] as Array).is_empty():
				found.append("%s has nothing for %s" % [slug, kind])
			for lines: Array in lists:
				for line: String in lines:
					if line.length() > MOST_TALK:
						found.append("%s: %s" % [slug, line])
	return found
