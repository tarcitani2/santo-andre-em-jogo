# Direção visual

![Alguém cobriu a oferta](disputa.jpg)

**Ideia: gibi impresso em papel velho.** Preto chapado, creme, carmim e mostarda, com granulação de papel por cima de tudo. Só o tabuleiro é 3D, sobre uma mesa de madeira; o resto é 2D. Tudo o que vale na mesa é papel: título, contrato, cobrança, carta. Quando alguém interrompe um negócio, um rosto enorme entra pela esquerda e grita, mas o papel com o valor e o relógio continua parado no lugar.

A direção é da pessoa (24/12/2026), que entregou as pranchas dos seis personagens (só no computador dela, ver K09) e os corpos em vetor. Desenhar rosto em código foi tentado quatro vezes e rejeitado: não volte a isso. Arte nova de gente vem da pessoa.

## Cores

| Nome no código | Valor | Significa |
|---|---|---|
| `INK` | `#131014` | Contorno, texto e fundo dos rótulos |
| `PAPER` | `#F6E5C7` | Onde se lê |
| `SLATE` | `#332A2F` | Sombra dura e teclas em repouso |
| `CLOCK` | `#F4B025` | A jogada da pessoa e o relógio |
| `STRIKE` | `#CC262E` | Interrupção: lance por cima, sabotagem, grito |
| `SIGNED` | `#66B89E` | Confirmado pelo servidor, defesa e foco do teclado |
| `DEBT` | `#8B1B2D` | Vencido ou sem volta |
| `TRANSIT` | `#8FB9CC` | Informação neutra, companhias, município |

Cor nunca trabalha sozinha: dono tem inicial, bairro tem pictograma, estado tem texto.

## Letras

- **Trilho**, fonte própria (`tools/build_font.gd`): letras maciças com cortes inclinados. Nome de lugar, título e grito.
- **Bahnschrift**, a letra de sinalização do Windows: valores, botões e texto. Reserva: Segoe UI.
- **Placa de rua**: igual à placa azul real de Santo André. “Rua” pequeno, nome grande, filete branco, bairro à direita.

A logo é da pessoa: `client/art/logo.png`, no menu, na partida, nos créditos e no centro do tabuleiro. O brasão branco, `client/art/crest.png`, aparece na abertura e nas passagens. As três barras `///` ficam no verso das cartas e no contrato.

## A tela da partida

![Vez da pessoa](partida.jpg)

Feita sobre o desenho da pessoa, `docs/design/partida-desenho.webp`. **Cada peça tem um lugar só dela em `client/scenes/match_screen.tscn`, e nada entra no lugar de outra.** Só um rosto ou uma carta cobre o tabuleiro, um por vez, e as notícias saem enquanto isso.

| Lugar | Peça em `client/scripts/hud/` | O que mostra |
|---|---|---|
| Alto, à esquerda | `TurnPlate` | De quem é a vez e o que falta fazer |
| Alto, no meio | `RoundPlate` | Rodada, meta e relógio, que pisca no último minuto |
| Alto, ao lado | `CityTags` | Eventos da cidade em vigor |
| Alto, ao lado da carteira | `MoreKey` | Botão compacto de engrenagem (`Mais` / `Esc`) |
| Esquerda | `PeopleStrip` | As pessoas. Nunca mostra o dinheiro dos outros |
| Canto inferior esquerdo | `News` | Log estilo chat translúcido com os 6 últimos eventos |
| Meio | `Table` e `Dice` | Tabuleiro 3D com a estação e os baralhos; dados 2.5D com quiques e selo de soma/`DUPLA!` |
| Tela cheia (sobre a partida) | `Impact` e `CardReveal` | Cut-in de corte diagonal em tela cheia (eventos fortes) e cutscene pública de cartas (`Sorte ou Revés`, eventos da cidade e efeitos públicos) |
| Sob o tabuleiro | `MomentBar` | Recado, relógio da disputa e no máximo duas teclas, em fila |
| Pé | `ToolKey` | Negociar, Propostas, Cartas e Banco |
| Direita | `Wallet` e `Dossier` | Meu dinheiro e uma folha por vez, com o número importante no pé |

- Dourado é “sua jogada”: as ferramentas ficam douradas quando nada é pedido e creme quando há uma tecla principal.
- O papel mais urgente ganha a folha: sabotagem, casa em consulta, disputa, proposta, cobrança, título.
- Botão que acabou de mudar de sentido não aceita clique por 0,35 s. Proposta recebida na própria vez traz os botões dela na folha, para ninguém aceitar um negócio ao tentar lançar os dados.
- Recusa e pausa aparecem na `MomentBar`, junto das teclas, nunca por cima.
- Tudo no meio do tabuleiro tem contorno de tinta: `MeshKit.ink` desenha a mesma forma maior e do avesso.

## Personagens

![O elenco](elenco.jpg)

Seis pessoas fixas, sem personalização: uma para cada lugar da mesa. Cada uma é de uma pessoa por sala.

| Nome | Apelido | Cor | Ritmo |
|---|---|---|---|
| Operário do ABC | Força industrial | `#5266B8` | Explosivo |
| Zé do Pastel | O ambulante oficial do ABC | `#F0A81C` | Debochado |
| O Barão | O mestre das negociações | `#B3202F` | Debochado |
| Doidinho do Centro | O prefeito da Oliveira Lima | `#1F8F77` | Avoado |
| O Rei do Rolê | O playboy da Portugal | `#37A2C6` | Explosivo |
| Madame da Figueiras | Dona da rua | `#9450A0` | Dramático |

As artes são as das pranchas, pixel a pixel; o jogo nunca redesenha nem reduz a paleta delas.

| Pasta em `client/art/` | O que tem | Onde aparece |
|---|---|---|
| `fichas/<nome>/` | Tamanho da prancha: seis reações, corpo, outras vistas e ações | Retratos e peças do tabuleiro |
| `fichas_hd/<nome>/` | As reações e o corpo, ampliados 3× pelo pacote da pessoa | Menu, sala, escolha, reação e resultado |
| `cast/<nome>/` | Recortes antigos | Reserva, e `joy`, que não existe entre as seis reações |

`Cast` procura nessa ordem. Reações: `calm`, `wary`, `rage`, `shock`, `smug` e `loss`. Todas usam a mesma escala (`Cast.face_room`), para ninguém mudar de tamanho ao mudar de cara. Vistas `front`, `profile`, `back34`, `back` e as ações ainda não têm uso.

`docs/design/pranchas/limpar.py` prepara essas pastas a partir do pacote `Santo-Andre.zip`, que fica fora do projeto. Só mexe na transparência: tira o fio de papel da borda, devolve o que a máscara automática comeu e tira o painel vermelho atrás do Operário e do Zé, porque no jogo o fundo é a cor de quem joga. O corpo do Operário usa a vista de frente: na outra, a figura grande da prancha cobre a perna. `recortar.py` fez os recortes antigos.

Todos olham para a direita. Por isso quem fala entra pela esquerda e o balão fica à direita.

### A escolha do personagem

![Escolha do personagem](personagem.jpg)

Desenhos da pessoa em `docs/design/elenco-telas/`. À esquerda o palco, à direita a folha do Elenco. Passar o mouse traz a pessoa ao palco, sair devolve a minha, e o clique escolhe. Quem já é de outro na sala aparece cinza, com “Em uso”.

| Peça em `client/scripts/casting/` | O que faz |
|---|---|
| `CastStage` | Cenário, luz, pessoa, letreiro e balão, cada um numa camada |
| `CastSheet` | Parede vermelha, papéis, os seis e a ficha |
| `CastTile` | Um cartão: inclina, coroa, brilho e “Em uso” |

**Movimento:** corte diagonal troca o cenário; a pessoa entra correndo com rastro, aterrissa com tranco e o balão estoura. No clique ela pula, com uma explosão atrás, e fala uma frase de compra de `Lines`. Parada, ela respira e as camadas seguem o mouse. Com movimento reduzido, tudo fica quieto.

As telas foram separadas em `client/art/stage/<nome>/` por `docs/design/elenco-telas/camadas.py`: `back.webp` é o cenário, com o que a pessoa escondia preenchido, e `hero.webp` é a pessoa. O corpo sob o letreiro é só uma mancha, por isso o letreiro anda sempre com ela. As três qualidades de cada um são só personalidade: não mudam regra nenhuma.

Nomes, frases e qualidades ficam em `Cast.PEOPLE`.

O ritmo muda a espera antes do golpe, o balanço e algumas falas: explosivo é imediato, dramático balança, debochado quase não se mexe, avoado percebe tarde.

`Acting` liga 19 ocasiões a 5 sentimentos; cada sentimento é uma imagem. Espera, golpe e pausa somam 2 s. Só evento público vira cena: o rosto nunca entrega saldo nem carta.

**Falas** (`Lines`): educada, leve (padrão) ou sem filtro. Cada computador escolhe a sua. O palavrão mais forte só volta depois de 45 s. Ofensa de identidade não entra em nenhum nível.

## Câmera e ritmo

A câmera fica parada sobre o tabuleiro e só se inclina um pouco para a casa que importa: disputa, rua à venda ou em consulta. Acontecimento forte dá um tranco. Os peões andam casa por casa, pulando.

Reação com mais de 2,6 s de atraso é descartada e vira só uma linha de texto. Quem perdeu a dianteira vê o próprio rosto; os outros veem quem cobriu.

**Menos movimento**, nos ajustes: pose estável e câmera quieta. O texto continua igual.

## Menus

![Menu](menu.jpg)

![Sala de espera](sala.jpg)

O menu segue um desenho da pessoa: faixa preta rasgada à esquerda e a cidade à direita, sem personagem. É feito de peças independentes:

| Para mudar | Faça |
|---|---|
| Lugares da cidade | Ponha a imagem 16:9 em `client/art/places/` e escreva uma linha em `client/scripts/menu/places.gd`. O assunto fica à direita, porque a faixa cobre a esquerda |
| Logo e brasão | Troque `client/art/logo.png` e `client/art/crest.png`, com fundo transparente |
| Itens do menu | Uma linha em `_build_verbs`, em `menu_screen.gd`, com texto, ícone, ação e som |
| Forma da faixa preta | A lista `EDGE` em `client/scripts/menu/menu_panel.gd`. Os botões se ajustam sozinhos |
| Créditos | A lista `CREDITS` em `client/scripts/dialogs/credits_dialog.gd` |

Os lugares trocam a cada 16 s; um clique no nome passa para o próximo. A sala usa o cartaz vermelho de `look/backdrop.gd`. A granulação de papel fica desligada no menu, porque as artes já têm a delas.

![Ajustes](ajustes.jpg)

![Abertura e passagem](passagem.jpg)

**Passagens** (`client/scripts/look/curtain.gd`): um círculo sem borda fecha no brasão, segura um instante e abre na tela seguinte. A troca acontece na hora, por baixo de uma foto da tela antiga, então a partida nunca espera. Antes da partida o brasão fica mais tempo. Com movimento reduzido a troca é seca.

**Abertura** (`client/scripts/screens/opening.gd`): o brasão enche de baixo para cima em 3 s enquanto as artes e os sons são carregados. Qualquer tecla ou clique pula.

**Foco:** o contorno segue a forma da tecla e só aparece para quem usa o teclado.

## O kit de peças

![Entrar na sala](entrar-na-sala.jpg)

![Abrir sala](abrir-sala.jpg)

![Créditos](creditos.jpg)

Janela nova se monta com `client/scripts/kit/`, sem desenhar nada:

| Peça | O que é |
|---|---|
| `Frame` | A moldura com título, X e papel. `FORM` inclina como cartaz e `WIDE` é larga. O conteúdo vai em `body` |
| `Banner`, `Emblems` | A faixa vermelha do título e o desenho colorido ao lado |
| `Field` | Etiqueta amarela com ícone sobre um `LineEdit` ou `OptionButton` |
| `SolidKey` | Botão com corpo: `GOLD` é a ação principal e `PAPER` a alternativa |
| `InfoRow` | Ícone, rótulo preto e texto numa caixa |
| `Slip`, `NoteBox`, `GildedText` | Recado que se ajusta ao espaço, número importante, letra dourada |
| `Marquee`, `Bubble`, `TraitPlate` | Letreiro com nome dourado, balão de fala, qualidade com ícone |
| `SettingRow`, `Gauge` | Linha de ajuste com ícone, nome e controle; barra de volume |
| `Postcard`, `LabelPlate` | Lateral rasgada com um lugar da cidade; plaquinha de texto |
| `SquareKey`, `OrLine` | O X de fechar e o “OU” |
| `CardBox`, `CardHead`, `Tag` | Folha dentro da janela, a faixa de título dela e a etiqueta de uma palavra |
| `TickRow`, `MoneyField`, `PersonKey` | Item que entra ou não no negócio, valor em milhares com teclas de somar, escolha de pessoa |
| `LevelDots`, `FactRow`, `IconDot` | Níveis de uma obra, linha com nome e valor, desenho pequeno na frente de um texto |
| `Blur`, `Overlay` | Fundo desfocado e o comportamento de janela: Esc, foco e entrada |

Cores e camadas da moldura ficam em `Frame.BORDERS`: mudar ali muda todas as janelas. As formas comuns estão em `Kit`. Abrir e entrar são telas separadas, por decisão da pessoa. Abas são `SolidKey` com `is_on`.

**Janelas da partida** (`client/scripts/dialogs/`, um arquivo para cada grande):

![Negociar](janela-negociar.jpg)

![Propostas](janela-propostas.jpg)

`Modal` junta moldura, conteúdo que rola e teclas no pé. Com `hugs`, a janela só tem a altura do que está escrito. Dourado é a ação principal, creme a alternativa e vermelho o que é disputa ou não tem volta. Um ícone de `Icons` já serve de desenho do título. São as peças dos menus com a disposição combinada; a pessoa ainda pode mandar artes próprias.

**Folha da direita** (`Dossier`): o que se lê vem de cima para baixo, as teclas ficam juntas embaixo e o número que importa vai no pé. Se não couber tudo, o desenho da rua sai antes de a folha rolar.

**Sala de espera** (`LobbyScreen`, `CastCard`): seis lugares com a pessoa, o nome e uma tira de cor que diz se está pronta. Embaixo, três folhas: convite, como se vence e a tecla da partida. Convidado vê as mesmas metas, sem poder mudar.

![Fim de jogo](resultado.jpg)

**Fim de jogo** (`ResultPoster`, `StandingRow`): quem venceu fica atrás da faixa preta, onde vão o nome e a frase. Nenhuma letra passa por cima do rosto.

## Trilha e sons

Samba-rock com metais, clima de malandragem e negociata. Tudo original e feito por código, em lá menor, para uma música dar lugar à outra e os sons de menu combinarem com elas.

| Música | Onde | Como é |
|---|---|---|
| `menu` | Menu e fim de jogo | O tema completo: metais, guitarra, surdo, cuíca, assobio |
| `lobby` | Sala de espera | O mesmo tema em bossa lenta |
| `match` | Partida | Só o chão: poucas notas, volume baixo, para durar uma hora sem cansar |
| `dispute` | Por cima de `match` | Tamborim, cordas e metais que entram quando alguém disputa uma rua ou sofre sabotagem |

`Music` troca de música devagar e abaixa a trilha quando toca um efeito. `dispute` tem os mesmos compassos e acordes de `match`: mudou um, mude o outro. Os sons de menu são sinos, madeira e um pouco da banda.

## O que ficou diferente da referência

| Referência | Aqui | Motivo |
|---|---|---|
| Rosto que mexe | Troca de imagem com tranco e balanço | Como num gibi, e a arte é a da pessoa |
| Peças e cidade detalhadas na mesa | Mesa limpa: a estação, dois baralhos, casinhas | Pedido da pessoa: menos carregado |
| Impact ou Anton nos títulos | Fonte própria | Identidade e licença do projeto |
| Texto do grito fixo | Fala por ocasião, com três níveis | Repetir a piada mata a piada |

## Como refazer

`.\dev.cmd art` recria fonte, ícone e efeitos a partir de `tools/`. A trilha e os sons de menu nascem em `tools/music/` (`tools/music/record.ps1`, precisa de Python com numpy). A arte dos personagens foi entregue pela pessoa. O resto nasce em código, em `client/scripts/`.
