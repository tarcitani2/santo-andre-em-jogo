class_name Changelog
extends RefCounted
## What changed from one version to the next, the newest first. The window "Novidades" shows it.
##
## MANDATORY: no version is published without its entry. scripts/check-changelog.ps1 reads this file
## and stops `dev.cmd check` and `dev.cmd dist` when the entry, its note or its changes are missing.
## Keep one entry for each version, with "version", "date" and "note" on lines of their own.

## Kind of change: the word on the slab and its colour.
const KINDS: Dictionary[StringName, Array] = {
	&"new": ["Novo", Color("2f9455")],
	&"rule": ["Regra", Color("8b1b2d")],
	&"better": ["Melhor", Color("1f4a80")],
	&"fixed": ["Conserto", Color("6b4020")],
}
const SIGNATURE := "Os desenvolvedores"
## `note` is the word of who makes the game, and the versions before the 0.6.0 have none.
const ENTRIES: Array[Dictionary] = [
	{
		"version": "0.7.2",
		"date": "28/12/2026",
		"title": "Link na hora",
		"note": "Fala, turma! Acabou a espera: o link para jogar pelo celular agora abre na hora, de qualquer rede. E cada PC tem o seu, sempre o mesmo, então dá para deixar o jogo na Tela de Início do celular e só tocar quando a sala abrir. Quem abre a sala precisa atualizar. O celular segue em beta: já rodou no iPhone, mas Android ainda não testamos. Achou problema, manda o print!",
		"changes": [
			[&"new", "Link na hora", "Em Abrir uma sala, escolha Já ao abrir em Link da internet. Antes levava de 3 a 15 minutos, às vezes mais."],
			[&"new", "Link que não muda", "O link é sempre o mesmo em cada PC. No celular, adicione à Tela de Início e use nas próximas salas."],
			[&"better", "Caiu, voltou", "Se a internet do anfitrião piscar, os celulares voltam sozinhos para o lugar deles."],
			[&"better", "Plano reserva", "Se o link novo estiver fora do ar, o jogo usa o antigo sozinho."],
		],
	},
	{
		"version": "0.7.1",
		"date": "28/12/2026",
		"title": "Porta mais bem guardada",
		"note": "Fala, turma! Essa é de segurança, então atualizem, principalmente quem abre a sala. Chutar senha ficou muito lento, estranho não tranca mais a entrada fácil e quem foi expulso espera 10 minutos para voltar. O jogo também escolhe a rede certa sozinho e já pode gerar o link da internet quando a sala abre. Esse link é gratuito, da Cloudflare, e anda demorando: às vezes passa de 15 minutos. O celular segue em beta. Achou problema, manda o print!",
		"changes": [
			[&"better", "Senha protegida", "Depois de 5 senhas erradas, só dá para tentar de novo a cada meio minuto. Prefira senhas compridas."],
			[&"better", "Entrada livre", "Quem não tem a senha não ocupa mais o lugar de quem quer entrar, nem gasta as vagas da partida."],
			[&"rule", "Expulso espera", "Quem o anfitrião tira da sala só volta depois de 10 minutos, mesmo com outro nome."],
			[&"new", "Link já ao abrir", "Ao abrir a sala, escolha Já ao abrir em Link da internet. Ele vai sendo gerado enquanto a turma chega."],
			[&"fixed", "Rede certa", "O jogo escolhe sozinho a rede que tem internet, e não mais a primeira da lista."],
		],
	},
	{
		"version": "0.7.0",
		"date": "28/12/2026",
		"title": "Agora no celular (beta)",
		"note": "Fala, turma! Agora dá para jogar pelo celular. Alguém abre a sala no PC, mostra o QR Code e o resto entra pelo navegador, sem instalar nada. Ainda é beta: testamos pouco em iPhone e quase nada em Android, então vai aparecer coisa torta. O link da internet também leva uns minutos para abrir. Achou problema, manda o print. Feliz 2027!",
		"changes": [
			[&"new", "Jogar pelo celular (beta)", "Na sala, clique em Celular / QR Code. iPhone e Android entram pelo navegador, na mesma mesa do PC. Ainda em teste."],
			[&"new", "Link da internet (beta)", "Para quem está em outra casa ou no 4G, sem rede virtual. Pode levar mais de 10 minutos, e o QR Code muda sozinho quando abrir."],
			[&"new", "Mesa de bolso", "O tabuleiro segue a jogada, os personagens reagem e o Jornal da Mesa guarda tudo o que aconteceu."],
		],
	},
	{
		"version": "0.6.0",
		"date": "26/12/2026",
		"title": "Uma cidade para cada feriado",
		"note": "Fala, turma! Essa versão saiu das partidas de vocês. O banco dava dinheiro fácil demais, cair em empresa não tinha graça e o trem de Natal era gringo. Agora o nome de cada um conta, os dados decidem a tarifa e o trem é o nosso. E o jogo troca de roupa e de música em cada feriado do ano. Joguem, reclamem e mandem mais ideias. Boas festas e um ótimo 2027!",
		"changes": [
			[&"rule", "Nome na praça", "O banco olha se você paga em dia. Quem honra pega mais dinheiro e juro menor; quem atrasa espera mais e pega menos."],
			[&"rule", "Tarifa das empresas", "Quem cai na empresa de outra pessoa joga os dados de novo, e a soma multiplica a tarifa. Com direito a choro."],
			[&"new", "Trem da CPTÊMI", "O Trem de Natal agora é o trem da cidade, com gorro, guirlanda e presentes no teto."],
			[&"new", "Feriados na mesa", "Os 14 feriados do jogo têm enfeites próprios na mesa, nos botões e na tela inicial."],
			[&"new", "Trilha de cada época", "O tema do jogo ganhou 14 versões: frevo, baião, choro, ijexá, valsa, desfile e outras."],
			[&"new", "Novidades", "Esta janela, com tudo o que muda em cada versão."],
			[&"new", "Rixas", "Os personagens agora se provocam pela história de cada um. Quem está na mesa ouve o que merece."],
			[&"better", "Fotos da mesa", "Agora aparece o rosto inteiro, com folga, até o começo do busto."],
			[&"better", "Créditos", "Viraram caso de polícia."],
		],
	},
	{
		"version": "0.5.3",
		"date": "26/12/2026",
		"title": "Atualizar na hora",
		"changes": [
			[&"new", "Botão Atualizar o jogo", "Procura versão nova na hora e, se der errado, diz o motivo."],
			[&"new", "Surpresa nos créditos", "Para quem for curioso."],
		],
	},
	{
		"version": "0.5.2",
		"date": "26/12/2026",
		"title": "Aviso com o jogo aberto",
		"changes": [
			[&"better", "Aviso de versão nova", "O jogo procura a cada 5 minutos na tela inicial, nunca no meio de uma partida."],
		],
	},
	{
		"version": "0.5.1",
		"date": "26/12/2026",
		"title": "O Trem de Natal",
		"changes": [
			[&"new", "Trem de Natal", "Uma vez por partida, a cidade apaga e o Seu Tonho passa jogando presentes no tabuleiro."],
			[&"rule", "Ofereceu, honrou", "A proposta vale por uma rodada inteira. Se faltar dinheiro na hora, o resto vira dívida."],
			[&"rule", "Cobrir é pagar mais", "Acabou o lance de R$ 1 só para ganhar tempo."],
			[&"rule", "Limites", "Até 5 propostas por pessoa e 2 disputas a cada vez de jogar."],
			[&"rule", "Preços", "Ruas mais baratas, aluguéis menores e venda ao banco por metade do valor."],
			[&"new", "Poder do anfitrião", "Dá para expulsar alguém e seguir sem esperar quem caiu."],
			[&"new", "Suas dívidas", "Veja tudo o que você deve e adiante parcelas."],
			[&"new", "Sorteio na tela", "Os dados decidem quem começa."],
			[&"new", "Músicas novas", "Para o elenco, a crise, a reta final e a vitória."],
			[&"fixed", "Rosto do Zé do Pastel", "Não some mais quando ele comemora."],
		],
	},
	{
		"version": "0.5.0",
		"date": "25/12/2026",
		"title": "As regras da turma",
		"changes": [
			[&"new", "Até 8 jogadores", "E dá para entrar com a partida já andando."],
			[&"new", "Feriados do ano", "Cartas e eventos próprios, do Carnaval ao Natal."],
			[&"new", "Atualização pelo jogo", "Ele avisa e baixa só o que mudou."],
			[&"rule", "Obras", "Uma por vez de jogar, e só quando você para de novo numa rua sua."],
			[&"rule", "Licença para construir", "Dá para oferecer dinheiro e visitas grátis."],
			[&"rule", "Cobrir oferta", "20 segundos em vez de 10."],
			[&"rule", "Dinheiro inicial", "R$ 1 milhão."],
			[&"better", "Valor da proposta", "Digitado do jeito que você quiser, já formatado."],
			[&"better", "Jogo menor", "91 MB para baixar, em vez de 188."],
		],
	},
	{
		"version": "0.4.0",
		"date": "25/12/2026",
		"title": "Elenco maior",
		"changes": [
			[&"new", "Sete personagens", "Treze no total, com reações próprias."],
			[&"new", "Quinze cartas", "Algumas para escolher em quem jogar."],
			[&"new", "Tabuleiro", "Nápoli, Baependi, Visconde de Mauá, Nova Limp e Ponto da Esfirra."],
			[&"better", "Tela da partida", "Tabuleiro maior, zoom na roda do mouse e a folha da direita numa gaveta."],
			[&"better", "Empréstimo entre amigos", "O jogo calcula a parcela sozinho."],
		],
	},
	{
		"version": "0.3.0",
		"date": "25/12/2026",
		"title": "A primeira para a turma",
		"changes": [
			[&"new", "Visual de gibi", "Seis personagens e lugares da cidade."],
			[&"new", "24 ruas reais", "Obras, cartas, prisão, eventos, banco e empréstimo entre amigos."],
			[&"new", "Disputa pública", "Qualquer um pode cobrir uma oferta."],
			[&"new", "Trilha original", "Muda com a tela e cresce na disputa."],
		],
	},
]


static func latest() -> String:
	return ENTRIES[0]["version"]


## Whether this person has not opened the window since the last version.
static func has_news() -> bool:
	return Preferences.seen_version != latest()


static func mark_seen() -> void:
	if has_news():
		Preferences.seen_version = latest()
		Preferences.save()
