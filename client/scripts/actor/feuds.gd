class_name Feuds
extends RefCounted
## What each character has against each other one, from the story of both. For each way of the pair
## there is a clean line, a light one and then the raw ones, with swearing and double meaning, only for who
## chose that strength in the settings. See Lines.
## Whoever is provoked answers with what they have against the first one. Banter only uses a pair
## when both are at the table.
##
## MANDATORY for a new character: a line to each one of its cast and one back from each of them, with
## at most Voices.MOST_TALK letters. `faults` lists what is missing and the tour fails for it. How to
## write them: docs/design/direcao-visual.md, "Rixas". Never about age, body, origin, gender,
## belief or being poor, and no flirting or double meaning with Biel, who still goes to school. The
## secret cast are all grown up and take two raw lines each.

const SAID: Dictionary[String, Dictionary] = {
	"operario": {
		"ze": ["Seu pastel é só vento, Zé.", "Trabalho fixo, já ouviu?", "Recheio murcho da porra!"],
		"barao": ["Barão nunca bateu ponto.", "Essa mão nunca viu graxa.", "Vai pegar no pesado, porra"],
		"doidinho": ["Dono de quê, meu filho?", "Larga a chave e trabalha.", "Enfia essa chave no torno!"],
		"rei": ["Eu pago à vista, playboy.", "Teu carro eu que montei.", "Rebaixado é teu saldo!"],
		"madame": ["Isso aqui era tudo mato!", "Bolsa cara, marmita vazia.", "Minha ferramenta é bruta."],
		"cadu": ["Forma logo, rapaz!", "Assembleia não paga conta.", "Vai trabalhar, desgraça!"],
		"tonho": ["Perdi o ponto por você!", "35 anos esperando o trem.", "Teu trem nunca entra, pô!"],
		"lurdes": ["Meu café ganha do cambuci.", "Esse gole me derrubou.", "Esse gole levanta defunto!"],
		"cleiton": ["Já tenho sete cartõezinhos", "Panfleto eu limpo graxa.", "Enfia no meio do leque!"],
		"ro": ["Eu durmo às nove, Rô.", "Meu segredo é o churrasco.", "Hora extra contigo? Topo."],
		"gilvao": ["Fita eu corto é na firma.", "Obra boa não tem Reels.", "Tapa meu buraco, prefeito"],
		"biel": ["Vem ver o torno, Biel!", "Já viu um cartão de ponto?", "Vai bater ponto, moleque!"],
		"juninho": ["Carrega motor, monstro!", "Na linha tu cansa, hein?", "Puxa ferro de verdade, pô!"],
	},
	"ze": {
		"operario": ["Tem pastel de hora extra!", "Tua folga é o meu lucro.", "Quer molhar o meu pastel?"],
		"barao": ["Fiado nem pra barão!", "Nobre que não paga, né?", "Paga, caloteiro do caralho"],
		"doidinho": ["Paga o de ontem, Doidinho!", "O dono da barraca sou eu!", "Larga meu óleo, desgraça!"],
		"rei": ["O Pix do papai não caiu!", "Ostenta, mas pede fiado.", "Teu Pix nunca sobe, hein?"],
		"madame": ["Madame come escondida!", "Luxo é o meu de queijo.", "Adora meu recheio, né?"],
		"cadu": ["Acabou o desconto, Cadu.", "Cê já deve trinta pastéis.", "Come fiado e ainda chora!"],
		"tonho": ["Meu pastel chega antes!", "Trem atrasa, óleo não.", "Meu óleo esquenta. E tu?"],
		"lurdes": ["Cambuci não enche barriga.", "Botou feitiço no recheio?", "Quer mexer meu tacho?"],
		"cleiton": ["Sai da frente da barraca!", "Panfleto embrulha pastel.", "Vou fritar teu cartãozinho"],
		"ro": ["De madrugada é mais caro.", "Guarda meu segredo, Rô!", "Pra você, recheio dobrado."],
		"gilvao": ["Inaugura a minha barraca!", "Promessa não é recheio.", "Promessa mole do caralho!"],
		"biel": ["Aqui não passa Black, não.", "Pastel não tem no app.", "Paga logo, pentelho!"],
		"chines": ["Rei, cê quebrou o caixa!", "Coroa não paga pastel!", "Comeu tudo e arrotou, pô!"],
	},
	"barao": {
		"operario": ["Bata o ponto, meu caro.", "Comprei a firma ontem.", "Ajoelhe e lustre a bota."],
		"ze": ["Pastel? Que pitoresco.", "Compro a feira e te demito", "Seu recheio é uma merda."],
		"doidinho": ["O dono sou eu, Doidinho.", "Essa chave não abre nada.", "Tire a mão do meu portão!"],
		"rei": ["Crédito não é fortuna.", "Fortuna não faz barulho.", "Playboy de merda parcelada"],
		"madame": ["Xeque, minha cara Madame.", "A rua é sua. Por enquanto.", "Quero sua rua. E a senhora"],
		"cadu": ["Quantos anos de curso?", "Integral tripla, nota zero", "Bacharel em porra nenhuma."],
		"tonho": ["Meu chofer não atrasa.", "Trem? Que ideia exótica.", "Seu trem é curto, senhor."],
		"lurdes": ["Já li essa jogada, Lurdes.", "Névoa não esconde falência", "Que porra há na caneca?"],
		"cleiton": ["Compromisso eu não assino.", "Nem com sete cartõezinhos.", "Enfie isso na sua galeria."],
		"ro": ["Segredos? Eu tenho cofre.", "Eu sei o seu preço, Rô.", "Seu beco já me viu entrar."],
		"gilvao": ["Corte a fita e se retire.", "Prefeito passa. Eu fico.", "Prefeito de merda nenhuma."],
		"biel": ["Traga o seu pai, menino.", "Herdar não é jogar.", "Chame o adulto, fedelho."],
		"tarcitani": ["Eu faço as regras, rapaz.", "Compro o seu código.", "Seu código é uma merda."],
	},
	"doidinho": {
		"operario": ["Eu conheço o seu chefe!", "Fui eu que abri a firma.", "Teu chefe me deve, porra!"],
		"ze": ["Põe na conta do dono, Zé!", "O dono do pastel sou eu!", "Me dá um grandão, Zé!"],
		"barao": ["Tenho a chave da mansão!", "Dormi no seu jardim, viu?", "Caguei no teu jardim, viu?"],
		"rei": ["Conheço o teu pai, garoto!", "Teu Pix caiu no chão!", "Playboy do caralho murcho!"],
		"madame": ["Meus cachorros te adoram!", "Eu passeio na sua rua.", "Tenho a chave do teu cofre"],
		"cadu": ["Dei aula nessa faculdade!", "Eu me formei antes, hein?", "Formado em enrolar, porra!"],
		"tonho": ["Eu sei um atalho, Tonho!", "A pé eu chego antes.", "Teu trem não sobe, Tonho!"],
		"lurdes": ["Já peguei essa neblina!", "Esse cambuci é batizado?", "Bebi tudo. Fiquei aceso!"],
		"cleiton": ["O calçadão é meu, Cleiton!", "Caramelo comeu o panfleto.", "Limpei com teu panfleto!"],
		"ro": ["Um dia ela casa comigo!", "Rô, eu tenho a chave!", "Minha chave cabe no beco!"],
		"gilvao": ["Prefeito aqui sou eu!", "Cortei essa fita antes.", "Tapar buraco é comigo!"],
		"biel": ["Conheço o teu motorista!", "Vem de ônibus comigo!", "Late igual meu cachorro!"],
		"tarcitani": ["Conheço quem fez o jogo!", "Tenho a chave do código!", "Apaguei teu jogo, hein?"],
	},
	"rei": {
		"operario": ["35 anos e nem um rolê?", "Meu carro vale tua firma.", "Aposenta essa ferramenta!"],
		"ze": ["Fecha a barraca pra mim!", "Pago o pastel no crédito.", "Teu pastel é pequeno, né?"],
		"barao": ["Barão nem tem seguidor.", "Teu rolê acaba às oito.", "Tá mole esse título, hein?"],
		"doidinho": ["Tá na lista não, mano.", "Essa chave abre camarote?", "Vaza do camarote, porra!"],
		"madame": ["Divide a rua em 12 vezes?", "Tua rua não tem balada.", "Me banca, Madame? Tô duro."],
		"cadu": ["Rolê de xerox eu dispenso.", "Pago a tua rematrícula.", "Sai da xerox, caralho!"],
		"tonho": ["Eu vou de carro, Seu Tonho", "Nem sei onde é a estação.", "Meu motor sobe rapidinho."],
		"lurdes": ["A serra tem balada?", "Nessa névoa some o carro.", "Isso aí sobe rápido, hein?"],
		"cleiton": ["Põe meu nome no panfleto!", "Sou VIP, sai da porta.", "Some, chiclete do caralho!"],
		"ro": ["Rô, me põe na lista!", "Fecho a noite no crédito.", "Hoje eu entro de graça?"],
		"gilvao": ["Me marca nesse Reels aí!", "Tenho mais like que você.", "Teu Reels é uma bosta!"],
		"biel": ["Aprende com o rei, Biel.", "Teu pai ou o meu, hein?", "Chora pro papai, moleque!"],
		"stone": ["Tira foto do meu carro!", "Eu tenho pose e carro.", "Tua pose é de rodoviária!"],
	},
	"madame": {
		"operario": ["Tire a botina do tapete!", "Graxa na minha rua, não.", "Que mãos… Lave essa merda."],
		"ze": ["Esse óleo no meu vestido!", "Fritura, só de longe.", "Seu recheio não me enche."],
		"barao": ["Título não paga IPTU.", "Barão falido? Clássico.", "Seu título não sobe mais."],
		"doidinho": ["Fora do meu jardim!", "Solte o portão, querido.", "Tire o cacete do portão!"],
		"rei": ["Muito brilho, pouco saldo.", "Seu crédito me dá pena.", "Garoto, você não me paga."],
		"cadu": ["Passeata aqui? Jamais!", "Leia menos, pague mais.", "Vá gritar na puta que… ai!"],
		"tonho": ["Trem na Figueiras? Nunca!", "Esse apito me dá enxaqueca", "Apite mais baixo, porra!"],
		"lurdes": ["Cambuci? Só em cristal.", "Que colete é esse, Lurdes?", "Que diabo tem nesse gole?"],
		"cleiton": ["Panfleto no meu portão?!", "Compro a galeria e fecho.", "Tire esse dedo da porta!"],
		"ro": ["Que barulho é esse, Rô?", "Sei quem sai do seu beco.", "Meu marido no seu beco?!"],
		"gilvao": ["E o asfalto da minha rua?", "Seu capacete é de enfeite.", "Tape logo esse buraco!"],
		"biel": ["Modos, mocinho!", "Conheço a sua mensalidade.", "Que garoto insuportável!"],
		"baiano": ["Serenata? Chamo a polícia.", "Flores? Prefiro escritura.", "Vá cantar no inferno!"],
	},
	"cadu": {
		"operario": ["Companheiro, greve já!", "35 anos e nem uma greve?", "Pelego do caralho!"],
		"ze": ["Meia-entrada no pastel?", "Teu pastel é inflação!", "Esse óleo é da ditadura!"],
		"barao": ["Abaixo a nobreza!", "Vou problematizar você.", "Teu título, no teu rabo!"],
		"doidinho": ["Vem pro meu coletivo!", "Cê tem mais aula que eu.", "A chave do DCE, porra!"],
		"rei": ["Ostentar é alienação!", "Teu Pix financia a crise.", "Playboy alienado de merda!"],
		"madame": ["Reforma na Figueiras já!", "Ocupei o seu jardim.", "Vou ocupar tua cama king!"],
		"tonho": ["Perdi a prova por você!", "Calculei teu atraso: tende", "Teu atraso me fodeu!"],
		"lurdes": ["Cambuci cura reprovação?", "Bebi e reprovei igual.", "Bebi e vi a coordenação!"],
		"cleiton": ["Panfleto meu é de luta!", "O seu não muda o mundo.", "Enfia essa ótica, porra!"],
		"ro": ["Eu viro a noite na xerox.", "Meu segredo é o histórico.", "Sofri no BCT, Rô. Me cura?"],
		"gilvao": ["Cadê o bandejão, prefeito?", "Vou vaiar no seu Reels.", "Fita no teu Reels, porra!"],
		"biel": ["Mensalidade é opressão!", "Teu pai paga o meu RU?", "Burguês mirim insuportável"],
		"lucas": ["Fiscal da norma opressora!", "Corrige o meu TCC?", "Gramático de merda!"],
	},
	"tonho": {
		"operario": ["Te levei 35 anos, Valdir!", "Atrasado é você, Valdir.", "Teu ponto é na caralha!"],
		"ze": ["Sem pastel no meu vagão!", "Apreendi os seus pastéis.", "Some com essa linguiça!"],
		"barao": ["Aqui todo mundo vai em pé.", "Nobre também espera.", "Vai em pé e calado, porra!"],
		"doidinho": ["Desce do trilho, Doidinho!", "Sem bilhete, sem viagem.", "Sai do trilho, desgraça!"],
		"rei": ["Vai de trem, playboy!", "Carrão parado na cancela.", "Meu trem é maior que o teu"],
		"madame": ["Próxima estação: humildade", "O trem não espera madame.", "Quer apitar no meu trem?"],
		"cadu": ["Meia só com carteirinha!", "Teu curso atrasa mais.", "Pula a catraca, vagabundo!"],
		"lurdes": ["Neblina na via, culpa sua!", "Sua névoa parou a linha.", "Tu embaçou meu vidro, né?"],
		"cleiton": ["Sem panfleto na estação!", "Jogou na via, vai catar.", "Passo por cima, desgraça!"],
		"ro": ["O último trem já foi, Rô.", "Madrugada não tem trem.", "Meu trem para no teu beco."],
		"gilvao": ["Corta fita, mas e o trem?", "Inaugura o ar-condicionado", "Cadê a verba, caralho?!"],
		"biel": ["Já viu uma catraca, Biel?", "Aqui o SUV não passa.", "Tira o fone, pentelho!"],
		"suzu": ["Show no vagão, não!", "Guitarra paga passagem.", "Baixa essa porra no vagão!"],
	},
	"lurdes": {
		"operario": ["Vejo hora extra no futuro.", "Beba um gole e se acalme.", "Um gole e ela levanta."],
		"ze": ["Sua lábia não me pega.", "Ponha cambuci no pastel!", "Seu tacho esfriou cedo."],
		"barao": ["Vejo sua ruína, Barão.", "A neblina come a nobreza.", "Caiu a coroa e a calça."],
		"doidinho": ["Sumiu na neblina de novo?", "Nem feitiço te acha.", "Some da minha serra, peste"],
		"rei": ["Vejo um boleto a caminho.", "Esse brilho sai com água.", "Muito motor, pouca marcha."],
		"madame": ["Seu luxo não sobe a serra.", "Rua chique também embaça.", "Desça do salto, danada!"],
		"cadu": ["Diploma? Não aparece aqui.", "Reprovou de novo, meu bem.", "Nem o capeta te forma."],
		"tonho": ["Eu atraso o trem, querido.", "Foi feitiço, não sinal.", "Seu trem broxou na serra."],
		"cleiton": ["Sumi com seus panfletos.", "Viro você num cartãozinho.", "Enrolo você e fumo."],
		"ro": ["Sua noite, minha neblina.", "Guardo segredo mais velho.", "Nosso caldeirão ferve, Rô."],
		"gilvao": ["Essa fita dá azar, viu?", "Vi seu Reels no fundo.", "Praga de serra pega, porra"],
		"biel": ["A névoa não é wi-fi, Biel.", "Suba a serra a pé, menino.", "Vou te assombrar, fedelho!"],
		"vitor": ["Leve um casaco, menino.", "A mochila te derrubou, né?", "Vá pra casa, desastrado!"],
	},
	"cleiton": {
		"operario": ["Entra e revela a foto!", "Troco de relógio de ponto?", "Entra e mete o carimbo!"],
		"ze": ["Teu ponto é meu, Zé!", "Pastel com cupom, chefia?", "Vou por cupom no teu óleo!"],
		"barao": ["Compro o ouro do Barão!", "Entra, patrão Barão!", "Entra tudo, patrão!"],
		"doidinho": ["Sai da minha calçada!", "Já te dei sete hoje.", "Sai, encosto do caralho!"],
		"rei": ["Limpo seu nome, chefia!", "Chip novo, playboy?", "Teu nome tá sujo pra porra"],
		"madame": ["Tem bijuteria, Madame!", "Dona, leva um cartãozinho!", "Entra gostoso, Madame!"],
		"cadu": ["Xerox a dez centavos!", "Curso rápido: esse forma!", "Quer foto 3x4 dessa merda?"],
		"tonho": ["Panfletei o seu trem todo.", "Meu cliente perdeu o trem!", "Colei no teu vagão. Todo!"],
		"lurdes": ["Panfleto na serra? Voou!", "Trago cliente até na névoa", "Bruxa, cola nesse golpe!"],
		"ro": ["Seu beco é minha entrada.", "Cartãozinho de madrugada?", "Entrei no beco e gamei."],
		"gilvao": ["Meu panfleto dá mais like.", "Prefeito, entra na ótica!", "Teu santinho limpa vidro!"],
		"biel": ["Capinha nova, chefia?", "Fala pro pai: tem oferta.", "Vai estudar, pestinha!"],
	},
	"ro": {
		"operario": ["Sei quem dormiu na firma.", "A noite te assusta, né?", "Mostra essa ferramenta."],
		"ze": ["Sei o que tem no recheio.", "Seu óleo tem história.", "Já provei. Faltou recheio."],
		"barao": ["Sei de onde veio o título.", "O beco te conhece, Barão.", "Você entra e sai rápido."],
		"doidinho": ["Comigo? Sem chance, bem.", "Nem se a chave fosse ouro.", "Guarda essa chavinha, vai."],
		"rei": ["Seu cartão não passa aqui.", "Você fica fora do camarote", "Cinco minutos e já acabou?"],
		"madame": ["Eu conto ou você conta?", "Sei quem paga essa bolsa.", "Seu marido mandou beijo."],
		"cadu": ["Assembleia? Era no meu bar", "A cola eu sei quem vende.", "Cola em mim e reprova."],
		"tonho": ["Falha de sinal? Sei…", "Sei onde o trem parou.", "Seu trem chega antes, né?"],
		"lurdes": ["Sua névoa esconde quem?", "Sei o que vai na caneca.", "A gente fode essa mesa."],
		"cleiton": ["Rasguei os seus sete.", "Da galeria eu sei tudo.", "Entrou e nem fez cosquinha"],
		"gilvao": ["Sei quantas vezes gravou.", "Seu sorriso é ensaiado.", "Pequena obra, muito vídeo."],
		"biel": ["Já passou da hora, menino.", "Vou ligar pro seu pai.", "Some daqui, pirralho!"],
		"baiano": ["Romântico não paga conta.", "Guarda essa carta, amor.", "Goza da vida e some, amor."],
	},
	"gilvao": {
		"operario": ["Vou inaugurar sua garagem!", "Valdir, segura essa fita.", "Pega firme na minha fita!"],
		"ze": ["Selo de pastel oficial!", "Vou asfaltar seu pastel.", "Vou inaugurar esse recheio"],
		"barao": ["Cadê o alvará do castelo?", "Título se ganha no voto!", "Seu castelo é puxadinho!"],
		"doidinho": ["Prefeito só tem um!", "Devolve a chave da cidade!", "Devolve a chave, porra!"],
		"rei": ["Lombada na sua rua já!", "Meu Reels bate o seu rolê.", "Vou te multar, caralho!"],
		"madame": ["Sorria, é obra na sua rua!", "Lombada na Figueiras já!", "Vou abrir sua rua toda!"],
		"cadu": ["Sem vaia na inauguração!", "Prometo: um dia cê forma.", "Vai vaiar tua mãe, porra!"],
		"tonho": ["Cortei a fita do seu trem.", "Inaugurei o seu atraso!", "Teu trem empaca no túnel!"],
		"lurdes": ["Vou asfaltar a neblina!", "Tirei a névoa no filtro.", "Passo o rolo na sua névoa!"],
		"cleiton": ["Meu santinho vale dez seus", "Panfleto bom tem meu rosto", "Tu entope até bueiro!"],
		"ro": ["Vou iluminar o seu beco!", "Rô, apaga esse vídeo.", "Abre o beco pra obra!"],
		"biel": ["Seu pai curtiu meu Reels!", "Um dia você vota em mim.", "Sai do meu Reels, moleque!"],
		"matheus": ["Taça? Eu corto a fita!", "Seu estádio, meu Reels.", "Vou expulsar tua torcida!"],
		"stone": ["Sai do meu enquadramento!", "Selfie na obra, só eu.", "Sai da minha obra, porra!"],
	},
	"biel": {
		"operario": ["Meu pai comprou a firma.", "Café em copo de vidro? Ew.", "Que papo de firma chato!"],
		"ze": ["Tem pastel gourmet, tio?", "Frito? Que cringe.", "Tá saindo óleo do óleo!"],
		"barao": ["Barão é tão 1800.", "Meu pai tem título melhor.", "Vai dormir, Drácula."],
		"doidinho": ["Chave física? Que cringe.", "Meu motorista te conhece?", "Sai do meu SUV, caramba!"],
		"rei": ["Seu carro é alugado, né?", "Ostentar é tão 2015.", "Playboy de marca genérica!"],
		"madame": ["Figueiras? Moro no Jardim.", "Minha avó tem essa bolsa.", "Que perfume é esse, credo!"],
		"cadu": ["Sua ecobag é tão triste.", "Assembleia tem wi-fi?", "Repetente profissional!"],
		"tonho": ["Trem? É um Uber comprido?", "Meu SUV não para, tio.", "Nunca pisei nessa lata!"],
		"lurdes": ["Isso é neblina ou filtro?", "Cambuci tem de morango?", "Que gosto de meia molhada!"],
		"cleiton": ["Papel? Me manda o QR.", "Cartãozinho? Só o Black.", "Bloqueado, chato!"],
		"ro": ["Meu pai não deixa.", "Meu motorista não entra aí", "Que lugar bizarro, hein?"],
		"gilvao": ["Seu Reels flopou, hein?", "Meu pai te bloqueou.", "Cringe do caramba!"],
		"vitor": ["Sua mochila é de que ano?", "Você leva a casa toda?", "Que mala horrorosa, credo!"],
	},
	"vitor": {
		"juninho": ["Carrega minha mochila?", "Sua tortinha tava boa…", "Tanto peito e zero cérebro", "Comi tua tortinha, porra!"],
		"lucas": ["Corrige minha redação?", "Derrubei lámen no blazer.", "Limpei a boca no contrato", "Teu blazer fede a lámen!"],
		"baiano": ["Cê chorou na novela, né?", "Quer lenço? Tenho três.", "Corno até na novela, mano!", "Chifrudo com trilha sonora"],
		"suzu": ["Sentei na sua guitarra…", "Abaixa? Tô estudando.", "Solo longo, corda curta.", "Toca baixo, caralho!"],
		"matheus": ["Me escolhe pro time?", "Tropecei na sua taça!", "Goleiro de merda, hein?", "Mijei na tua chuteira."],
		"chines": ["Sua coroa é de comer?", "Comi uma batata sua…", "Coroa de corno do BK!", "Peidou de novo, né, porra?"],
		"stone": ["Saí na sua foto, foi mal.", "Pisquei em todas.", "Teu melhor lado é a bunda.", "Broxei só de ver a selfie."],
		"tarcitani": ["Achei um bug! Foi mal.", "Derrubei água no código.", "Teu jogo trava na hora H!", "Quebrei tua merda de jogo!"],
		"biel": ["Me empresta o Black?", "Teu motorista me leva?", "Me paga um lanche, chato!"],
		"lurdes": ["Me perdi na sua neblina!", "Derrubei o cambuci, dona.", "Bebi suco? Tava azedo!"],
	},
	"juninho": {
		"vitor": ["Essa mochila é supino?", "Treina com ela, frango!", "Só carrega peso morto: tu.", "Que mala pesada… é você!"],
		"lucas": ["Lámen não é proteína!", "Óculos não conta como peso", "Só levanta hashi, porra!", "Nem com ajuda tu levanta!"],
		"baiano": ["Coração também é músculo!", "Chora na esteira, vai!", "Chifre pesa igual anilha!", "Corno também treina perna!"],
		"suzu": ["Carrega o amplificador!", "Dedo forte não é perna.", "Mão rápida, né, solteirão?", "Pega no pesado, porra!"],
		"matheus": ["Taça eu levanto com um.", "Camisa dez, peso dez?", "Artilheiro só no banheiro!", "Perna boa, pontaria bosta."],
		"chines": ["Batata é carbo, rei!", "Paga dez pela coroa!", "Engole tudo e não cresce!", "Sua com ketchup, porra!"],
		"stone": ["Pose não é repetição.", "O espelho é da academia!", "Shape de travesseiro, né?", "Duro só na foto, né?"],
		"tarcitani": ["Levanta dessa cadeira!", "Programa um agachamento.", "Bunda quadrada de cadeira!", "Só levanta garrafinha, né?"],
		"operario": ["Bate ponto no supino!", "Hora extra é na academia.", "Aguenta ferro, Valdir?"],
	},
	"lucas": {
		"vitor": ["Três erros numa frase.", "Sua mochila pede alvará.", "Seu texto é um estupor.", "Errou até o palavrão."],
		"juninho": ["Monstro leva vírgula antes", "Halter não é argumento.", "Músculo sem concordância.", "Muito peito, pouca crase."],
		"baiano": ["Amor não é cláusula.", "Drama sem fundamento.", "Corno, com C maiúsculo.", "Chifre se declara no IR."],
		"suzu": ["Silêncio, por obséquio.", "Sua letra não tem verbo.", "Ereto, só o pedestal.", "Barulho do caralho. Grato."],
		"matheus": ["Tecnicamente, foi falta.", "Taça sem nota fiscal.", "Especialista em gol contra", "Perna de pau, em cartório."],
		"chines": ["Coroa de papel não vale.", "Batata não é documento.", "Lave a mão, seu porco.", "Majestade do refluxo."],
		"stone": ["Selfie não é assinatura.", "Legenda com erro, Stone.", "Bonito, oco e reprovado.", "Pedra dura, cabeça idem."],
		"tarcitani": ["Falta vírgula no código.", "Li o seu manual. Sofri.", "Código porco, meu caro.", "Você testou isso? Porra."],
		"cadu": ["Integral não é argumento.", "Sua faixa tem um erro.", "Leia a porra do edital."],
	},
	"baiano": {
		"vitor": ["O dado caiu, não chore.", "Tu perdeu foi o capítulo.", "Tu entra e pede desculpa!", "Vá tropeçar no inferno!"],
		"juninho": ["Tu ama mais o halter, né?", "Braço forte, alma carente.", "Tu geme mais que motel!", "Agarre gente, não halter!"],
		"lucas": ["Amor não tem rodapé!", "Tu corrigiu minha carta?!", "Tu lê bula até no motel!", "Vá corrigir a sua mãe!"],
		"suzu": ["Toca uma pra eu sofrer!", "Essa guitarra me traiu.", "Teu dedo é bom, viu? Oxe!", "Me toque, digo, toque aí!"],
		"matheus": ["Taça não te abraça, viu?", "Perder por amor é vitória.", "Tu entra e já perde, né?", "Chuta torto em todo canto!"],
		"chines": ["Rei sem rainha, que dó.", "Tu trocou amor por batata!", "Tu come tudo, até a ex!", "Miserável, tire a mão daí!"],
		"stone": ["Pedra também se parte.", "Tu ama é o espelho!", "Tu leva espelho pro motel!", "Case consigo, desgraça!"],
		"tarcitani": ["Teu código não tem alma.", "Programe um amor pra mim!", "Nem teu servidor levanta!", "Teu jogo fode meu coração!"],
		"ro": ["Rô, esse coração é seu!", "Me conte um segredo, Rô!", "Me quebre todinho, Rô!"],
		"madame": ["Madame, case comigo!", "Moro nessa rua por amor!", "Me adote e me use, Madame!"],
	},
	"suzu": {
		"vitor": ["Cuidado com o cabo.", "Tropeçou no meu solo.", "Desafina até calado.", "Tira a bunda do meu ampli."],
		"juninho": ["Halter não é bateria.", "Grunhiu fora do tom.", "Geme no tom, caralho.", "Muito peso, zero swing."],
		"lucas": ["Fala menos. Toca algo.", "Vírgula não faz refrão.", "Rapidinha de três acordes.", "Enfia a vírgula na pausa."],
		"baiano": ["Chora em ré menor.", "Sofrência não é rock.", "Corno em sol maior.", "Chifre dá ótima letra."],
		"matheus": ["Sua torcida desafina.", "Troféu eu ganho sentado.", "Acabou antes do refrão?", "Hino de merda. Troca."],
		"chines": ["Não mastiga no meu solo.", "Troca a coroa por ritmo.", "Arrotou no tom. Respeito.", "Tira o dedo oleoso daí."],
		"stone": ["Flash no meu show, não.", "Posa menos, toca mais.", "Bonito mudo. Continua.", "Playback até no motel."],
		"tarcitani": ["Tira o fone e me ouve.", "Seu jogo pede o meu solo.", "Sobe o som, broxa.", "O que toca aí? Gemido?"],
		"tonho": ["Seu apito tá em dó.", "Atraso não é compasso.", "Enfia o apito no compasso."],
	},
	"matheus": {
		"vitor": ["Fica no banco, Vitor.", "Mochila não joga bola.", "Mochileiro enche-saco!", "Entra em campo, faz merda!"],
		"juninho": ["Força não é gol!", "Fominha de tortinha!", "Chuta forte e pra fora!", "Bomba só na bunda, né?"],
		"lucas": ["Blazer? Vai pro vestiário.", "Regra é com o juiz.", "Bandeirinha do caralho!", "Cartão no teu rabo, juiz!"],
		"baiano": ["Chora no vestiário!", "Paixão é a camisa dez.", "Corno titular absoluto!", "Levou bola nas costas, né?"],
		"suzu": ["Toca o hino da vitória!", "Show é no meu estádio.", "Só pega em guitarra, né?", "Toca no banco, reserva!"],
		"chines": ["Larga a batata e corre!", "Rei da arquibancada!", "Marca o cara, não o lanche", "Só dribla a fila, porra!"],
		"stone": ["Foto, só do campeão.", "Modelo não cabeceia.", "Só beija taça dos outros!", "Cai sozinho, seu mole!"],
		"tarcitani": ["Arruma esse dado, dev!", "Pede VAR no seu código!", "Dado viciado do caralho!", "Nem no teu jogo tu ganha!"],
		"gilvao": ["Inaugura o meu estádio!", "Fita não é taça.", "Cadê a grama, caralho?!"],
	},
	"chines": {
		"vitor": ["Que lanche tem na mochila?", "Comi seu lanche. Hehe.", "Usei tua mochila. Hehe.", "Caguei no teu recreio."],
		"juninho": ["Vou comer sua tortinha.", "Morango é do rei.", "Lambi tua tortinha toda.", "Teu whey tem gosto de pé."],
		"lucas": ["Seu lámen ou o meu?", "Comi a cláusula sete.", "Mijei no lámen. Hehe.", "Comi a prova do crime."],
		"baiano": ["Casa com uma batata.", "Novela dá fome.", "Chifre combina com coroa.", "Tua ex cozinha bem, hein?"],
		"suzu": ["Palheta é salgadinho?", "Comi a sua palheta.", "Peidei em dó menor.", "Limpei a mão na guitarra."],
		"matheus": ["Nessa taça cabe batata?", "Taça boa pra milkshake.", "Usei a taça. Não bebe.", "Tua chuteira virou prato."],
		"stone": ["Pedra de sal? Adoro.", "Tira foto da minha batata.", "Passei a mão no teu… terno", "Limpei a boca na gravata."],
		"tarcitani": ["Põe batata no jogo.", "Comi o seu teclado.", "Peidei no teu fone. Hehe.", "Caguei no teu código."],
		"ze": ["Um de tudo, Zé!", "Seu pastel é do rei.", "Me dá esse grandão, Zé."],
	},
	"stone": {
		"vitor": ["A mochila estraga a foto.", "Sai do quadro, Vitor.", "Que mochila feia da porra.", "Nem de costas tu presta."],
		"juninho": ["Suor não combina comigo.", "Shape bom. O meu é melhor.", "Inchou em cima. E o resto?", "Todo duro e sem molejo."],
		"lucas": ["Corrige a minha beleza.", "Esse blazer é da estação?", "Terno de velório, broxa.", "Lê meus lábios: feio."],
		"baiano": ["Chora de perfil, fica bem.", "Coração mole dá close ruim", "Você geme chorando, credo.", "Bonito eu, corno você."],
		"suzu": ["O clipe sou eu.", "Toca, que eu faço a capa.", "Toca melhor no escuro.", "Teu solo não me levanta."],
		"matheus": ["Sua taça é bom espelho.", "Campeão de foto tremida.", "Só dorme com o troféu, né?", "Suado, mole e vice."],
		"chines": ["Coroa torta, Chinês.", "Ketchup no terno, não!", "Rei seboso do caralho.", "Tira a boca do meu close."],
		"tarcitani": ["Faltou me pôr na capa.", "Me renderiza em 4K.", "Tira meu terno em 4K, vai.", "Teu jogo é feio sem mim."],
		"gilvao": ["Meu close tem luz melhor.", "Você sorri demais.", "Sorriso de merda, hein?"],
		"rei": ["Seu camarote me serve.", "Seu brilho é o meu fundo.", "Playboy sem filtro é feio."],
	},
	"tarcitani": {
		"vitor": ["Quem derrubou o servidor?", "Vitor, larga esse cabo.", "Você é a porra do bug.", "Desinstala essa mochila."],
		"juninho": ["Levanta o servidor, vai.", "Seu peso travou o jogo.", "Muito hardware, pouca RAM.", "Bomba não é atualização."],
		"lucas": ["Abre um chamado, Lucas.", "Vírgula é erro de sintaxe.", "Vírgula no teu rabo, Lucas", "Teu parecer é spam, porra."],
		"baiano": ["Amor não compila.", "Seu drama vaza memória.", "Fiz backup do teu chifre.", "Deletei tua ex. De nada."],
		"suzu": ["Meu fone cancela você.", "Eu botei mudo no jogo.", "Mutei essa porra.", "Teu solo dá timeout."],
		"matheus": ["Eu fiz o dado, Matheus.", "Te enfraqueci no patch.", "Ruim pra caralho no dado.", "Programei tua derrota."],
		"chines": ["Tira a batata do teclado!", "Você é meu bug favorito.", "Tem pentelho na batata!", "Meu teclado, seu porco!"],
		"stone": ["Selfie pesa na memória.", "Seu ego não cabe no disco.", "Te renderizei broxa.", "Seu ego fode minha GPU."],
		"barao": ["As regras fui eu que fiz.", "Tutorial é comigo, Barão.", "Te apago do jogo, porra."],
		"doidinho": ["Essa chave é de teste?", "Eu conheço o dono: sou eu.", "Quem te deu acesso, porra?"],
	},
}


## Whether that one has something to say to the other.
static func has(from: int, to: int) -> bool:
	return Cast.is_valid(from) and Cast.is_valid(to) and SAID.get(Cast.slug(from), {}).has(Cast.slug(to))


static func line(from: int, to: int, salt: int) -> String:
	var options: Array = SAID[Cast.slug(from)][Cast.slug(to)]
	if Preferences.language == Lines.CLEAN:
		return options[0]
	# Who asked for the raw ones gets them, with a light one now and then to rest.
	if Preferences.language == Lines.RAW and absi(salt) % 4 > 0:
		options = options.slice(Lines.RAW)
	else:
		options = options.slice(0, Lines.RAW)
	return options[absi(salt / 4) % options.size()]


## Everything that is missing, too long, repeated or about nobody, for whoever is testing.
static func faults() -> Array[String]:
	var found: Array[String] = []
	var known: Dictionary[String, int] = {}
	for character: int in Cast.count():
		known[Cast.slug(character)] = character
	for from: int in Cast.count():
		for to: int in Cast.count():
			if from != to and Cast.is_secret(from) == Cast.is_secret(to) and not has(from, to):
				found.append("%s has nothing for %s" % [Cast.slug(from), Cast.slug(to)])
	var heard: Dictionary[String, bool] = {}
	for from: String in SAID:
		for to: String in SAID[from]:
			if not known.has(from) or not known.has(to) or from == to:
				found.append("nobody is %s or %s" % [from, to])
			elif not has(known[to], known[from]):
				found.append("%s does not answer %s" % [to, from])
			if (SAID[from][to] as Array).size() <= Lines.RAW:
				found.append("%s needs a clean, a light and a raw line for %s" % [from, to])
			for text: String in SAID[from][to]:
				if text.length() > Voices.MOST_TALK or heard.has(text):
					found.append("%s to %s: %s" % [from, to, text])
				heard[text] = true
	return found
