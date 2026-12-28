# Direção visual

![Alguém cobriu a oferta](disputa.jpg)

**Ideia: gibi impresso em papel velho.** Preto chapado, creme, carmim e mostarda, com granulação de papel por cima de tudo. Só o tabuleiro é 3D, sobre uma mesa de madeira; o resto é 2D. Tudo o que vale na mesa é papel: título, contrato, cobrança, carta. Quando alguém interrompe um negócio, um rosto enorme entra pela esquerda e grita, mas o papel com o valor e o relógio continua parado no lugar.

A direção é da pessoa (24/12/2026), que entregou as pranchas dos seis personagens (só no computador dela, ver K09) e os corpos em vetor. Desenhar rosto em código foi tentado quatro vezes e rejeitado: não volte a isso. Arte nova de gente vem da pessoa.

**No celular vale a mesma direção**, com as peças arrumadas para o polegar: `docs/design/interface-celular.md`. Mudou algo aqui, mude lá também.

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

A logo é o brasão branco da pessoa, `client/art/crest.png`: menu, créditos (sobre placa preta), abertura, passagens e ícone. A versão colorida com o nome do jogo ficou guardada em `docs/design/logo-colorida.png` e não vai no jogo. As três barras `///` ficam no verso das cartas e no contrato.

## A tela da partida

![Vez da pessoa](partida.jpg)

Feita sobre o desenho da pessoa, `docs/design/partida-desenho.webp`. **Cada peça tem um lugar só dela em `client/scenes/match_screen.tscn`, e nada entra no lugar de outra.** Só um rosto ou uma carta cobre o tabuleiro, um por vez, e as notícias saem enquanto isso.

| Lugar | Peça em `client/scripts/hud/` | O que mostra |
|---|---|---|
| Alto, à esquerda | `MyCard` | Meu rosto, se é minha vez e o que falta fazer, dinheiro e patrimônio. Só eu vejo o dinheiro |
| Alto, no meio | `RoundPlate` | Rodada, meta e relógio, que pisca no último minuto |
| Alto, ao lado | `CityTags` | Eventos da cidade em vigor |
| Alto, ao lado da gaveta | `MoreKey` | Botão compacto de engrenagem (`Mais` / `Esc`) |
| Esquerda | `PeopleStrip` | Os outros (`SeatCard`), na ordem em que jogam depois de mim. Nunca mostra o dinheiro deles |
| Canto inferior esquerdo | `News` | Log estilo chat translúcido com os 6 últimos eventos |
| Meio | `Table` e `Dice` | Tabuleiro 3D com a estação e os baralhos; dados 2.5D com quiques e selo de soma/`DUPLA!` |
| Tela cheia (sobre a partida) | `Impact` e `CardReveal` | Cut-in de corte diagonal em tela cheia (eventos fortes) e cutscene pública de cartas (`Sorte ou Revés`, eventos da cidade e efeitos públicos) |
| Sob o tabuleiro | `MomentBar` | Recado, relógio da disputa e no máximo duas teclas, em fila |
| Pé | `ToolKey` | Negociar, Propostas, Cartas e Banco |
| Direita, de cima a baixo | `Drawer` | A gaveta com uma folha (`Dossier`) por vez |

- Quem está na vez tem o cartão maior, dourado e com brilho que respira, o nome numa faixa vermelha e o que falta fazer (`TurnText`). O meu cartão não muda de tamanho, para o dinheiro ficar sempre no mesmo ponto.
- Dourado é “sua jogada”: as ferramentas ficam douradas quando nada é pedido e creme quando há uma tecla principal.
- O papel mais urgente ganha a folha: sabotagem, casa em consulta, disputa, proposta, cobrança, título.
- Botão que acabou de mudar de sentido não aceita clique por 0,35 s. Proposta recebida na própria vez traz os botões dela na folha, para ninguém aceitar um negócio ao tentar lançar os dados.
- Recusa e pausa aparecem na `MomentBar`, junto das teclas, nunca por cima.
- Tudo no meio do tabuleiro tem contorno de tinta: `MeshKit.ink` desenha a mesma forma maior e do avesso.
- A borda da mesa (`TableDecor`) fica sobre o 3D e atrás do HUD, com vinheta suave o ano todo. Quem diz o feriado é o servidor, pela data do anfitrião.
- Cada feriado põe na mesa **coisas dele**, e nenhum repete as de outro com cor trocada: só o Natal tem luzes. Os desenhos ficam em `client/art/season/<feriado>/`, e trocar ou tirar um arquivo muda a mesa sem mexer em código: `canto`, `a` e `b` são os três objetos; `pende0`, `pende1`... pendem do alto; `faixa` contorna a mesa; `solto0`... são as miudezas. Os outros três vestem a tela inicial: `brasao`, `borda` e `voa0`...
- Ficam um pouco fora de foco, desviam do tabuleiro em qualquer formato de tela e somem quando alguém aproxima a câmera.

![A mesa em cada feriado](festas.jpg)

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

As artes são as das pranchas; o jogo nunca redesenha ninguém. Elas são só ampliadas.

| Pasta em `client/art/` | O que tem | Onde aparece |
|---|---|---|
| `fichas/<nome>/` | Dez reações e corpo, em 2× a prancha; outras vistas e ações no tamanho dela | Retratos e peças do tabuleiro |
| `fichas_hd/<nome>/` | As reações e o corpo, em 4× | Menu, sala, escolha, reação e resultado |
| `cast/<nome>/` | Recortes antigos | Reserva, e `joy`, que não existe entre as seis reações |

`Cast` procura nessa ordem. Reações: `calm`, `wary`, `rage`, `shock`, `smug` e `loss`. Todas usam a mesma escala (`Cast.face_room`), para ninguém mudar de tamanho ao mudar de cara. Vistas `front`, `profile`, `back34`, `back` e as ações ainda não têm uso.

`limpar.py` e o `recortar.py` de `docs/design/pranchas/` fizeram os recortes da 0.3.0, hoje usados só nas vistas e ações sem uso. O corpo do Valdir usa a vista de frente: na outra, a figura grande da prancha cobre a perna.

Os 22 personagens saem de `docs/design/pranchas-novas/recortar.py`: a prancha é ampliada 4× pelo Real-ESRGAN, que só amplia, e recortada depois. O fundo só entra por onde o traço está aberto; vãos fechados, falhas do traço e o que sai são anotados à mão no próprio script. Com `--ver <pasta>` ele grava folhas de conferência. Figura nova: deixe o Godot importar e rode `importar.py`, da mesma pasta, que liga o WebP com perda e os `mipmaps`. `docs/design/pranchas/ampliar_menores.py` ampliou as caras do Valdir, do Cadu e do Doidinho e nove cenários, que tinham metade do tamanho dos outros. `tools/measure_heads.py` mede onde está a cabeça em cada cara, e os retratos centralizam por ela. `docs/design/pranchas/ampliar.py` cuida do que Zé, Barão, Rei e Madame têm fora das pranchas: o palco e `bored`, `laugh`, `sweat` e `cheer`. O passeio `.\scripts\tour.ps1 -Windowed -Part elenco` fotografa cada um no palco.

Quase todos olham para a direita. Por isso quem fala entra pela esquerda e o balão fica à direita.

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

### O elenco secreto

Os nove **SZ Boys** só aparecem na escolha depois de digitar no menu, sem nenhuma janela aberta: cima, cima, baixo, baixo, direita, esquerda, espaço, Enter. Fica liberado naquele computador (`Preferences.secret_cast`). Quem não digitou vê os nove normalmente quando outra pessoa joga com um deles.

| Peça em `client/scripts/secret/` | O que faz |
|---|---|
| `SecretCode` | Ouve o teclado do menu. Nada denuncia o segredo até a quinta tecla; daí em diante cada acerto é um carimbo. As duas últimas não chegam ao botão escolhido |
| `SecretReveal` | O relógio, a música, o atalho Esc e a saída |
| `SecretShatter` | Batidas 0 a 8: três golpes quebram o menu e um redemoinho engole os cacos |
| `SecretLock` | 8 a 12: a chave cai no escuro, entra e gira; o escuro abre como porta |
| `SecretParade` | 12 a 34: um por um, a mão com a chave sai da tela sobre um caleidoscópio do próprio rosto; depois os nove de uma vez |
| `SecretParty` | 34 em diante: túnel feito das fotos da cidade, letreiro e dança, em volta que não acaba |

Tudo é desenhado a partir de uma batida da música (130 por minuto), então qualquer instante pode ser fotografado: `.\scripts\tour.ps1 -Windowed -Part segredo`. A música é `sz`, em `tools/music/baile.py`. Mudou um tempo num lado, mude no outro. Com movimento reduzido, vai direto para o fim, sem tremor nem clarão. Há um só clarão por golpe, nunca pisca-pisca.

Cada um tem voz própria em `Voices`: 19 ocasiões e 7 conversas, nas três forças de linguagem. O passeio confere se falta alguma ou se passa do tamanho.

**Falas** (`Lines`): educada, leve (padrão) ou sem filtro. Cada computador escolhe a sua. O palavrão mais forte só volta depois de 45 s. Ofensa de identidade não entra em nenhum nível.

### Rostos vivos

As fotinhos dos cartões respiram e trocam de cara (`Portrait.feel`). `Banter` decide quando, só com o que todos veem:

| Quando | O que acontece |
|---|---|
| Algo acontece com alguém | O rosto guarda o sentimento por uns 4 s; em metade dos azares, um rival debocha |
| 8 s sem jogada | Quem está na vez fica pensativo |
| 17 s | Um rival apressa, e a pessoa responde |
| 27 s | Alguém põe a mão no rosto, entediado |
| 38 s, e depois a cada 13 s | Dois se provocam, ou o ciclo recomeça |
| Metade das vezes de jogar, logo no começo | Uma rixa: dois personagens que se conhecem trocam farpas |

A fala ocupa o lugar do nome dentro do próprio cartão, então nunca cobre outra peça. As frases ficam em `Lines.TALK`, nos mesmos três níveis dos gritos. Nada é redesenhado: são as reações das pranchas. Ajustes → Jogo desliga as provocações.

### Fotos pequenas

Toda foto do HUD, das janelas e dos créditos mostra **o rosto inteiro, com um pouco de folga, até o começo do busto**. Nunca aproxime mais que isso. `Cutout.draw_head` enquadra pelas medidas de `Heads`, e quando o desenho acaba antes da moldura prolonga só o ombro. Personagem ou cara nova: rode `python tools/measure_heads.py`.

### Rixas

Cada personagem tem o que dizer de cada outro do seu elenco, pela história dos dois: a Rô não dá chance para o Doidinho, o Barão e o Tarcitani discutem quem faz as regras. Ficam em `Feuds` (`client/scripts/actor/feuds.gd`).

- A rixa só aparece se **os dois estão na mesa**, conectados e sem falir. Quem sai no meio não fala nem é citado.
- Um nome sobre o balão diz para quem é. Quem ouve responde com a rixa dele contra o primeiro.
- Níveis: a primeira fala é limpa, a segunda é leve e as outras são pesadas, com palavrão e duplo sentido, só para quem escolheu “sem filtro” nos Ajustes.

**Obrigatório para todo personagem novo.** Ele só entra quando tiver, com cada um do mesmo elenco, a ida e a volta:

1. Escreva pelo menos três falas dele para cada um (limpa, leve e pesada) e três de cada um para ele. Nos SZ Boys são duas pesadas.
2. Parta da ficha: profissão, bordão, mania, lugar. A fala tem de servir só para aquele par; se serve para qualquer um, é provocação comum e vai em `Lines.TALK`.
3. Até 26 letras, sem repetir nenhuma outra.
4. Nunca sobre cor, corpo, idade, gênero, origem, religião ou pobreza. Nada de duplo sentido com quem é menor de idade na ficha, como o Biel.
5. SZ Boys são pessoas de verdade: palavrão e duplo sentido, sim; descrever ato sexual, não.

O passeio `.\dev.cmd tour -Part rixas` reprova par que falta, fala comprida ou repetida e citação de quem não está na mesa. Para ver uma, modo desenvolvedor, “Dois se provocam”.

### Cartas

![Uma carta que foi para a mão](carta.jpg)

A carta fica na tela pelo tempo de leitura (até 11 s), com uma barra, e um clique ou Enter fecha. Diz o efeito, o valor em dinheiro e, se vai para a mão, **quando** e **em quem** se usa (`Cards.usage`). A que vai para a mão só aparece para o dono. O peão espera a leitura antes de andar. Se começa uma disputa, a carta sai na hora. Em `HandDialog` a tecla diz por que não dá para usar agora, e `TargetDialog` mostra os alvos possíveis e a jogada em palavras.

## A tarifa

![A cena da tarifa](tarifa.jpg)

`FareScene`, 4,6 s: quem paga à esquerda, os dados no meio, quem recebe à direita. As lágrimas e o dinheiro sobem até a mesma altura, que é o número dos dados. As falas mudam com a companhia (`PAYS` e `RECEIVES`). Um clique depois do valor encurta. Fotos: `.\scripts\tour.ps1 -Windowed -Part tarifa`.

## O Trem de Natal

![O trem na mesa](trem.jpg)

Mesmo princípio do segredo: `TrainShow.play(batida)` põe cada peça no lugar daquele instante, então qualquer momento pode ser fotografado com `.\scripts\tour.ps1 -Windowed -Part trem`. A tabela de batidas está no começo de `train_show.gd` e de `tools/music/trem.py`: mudou um tempo num lado, mude no outro.

| Peça | O que faz |
|---|---|
| `TrainModel` | Trem da CPTÊMI enfeitado, trilho e caixas, em `MeshKit`; `loft` e `cap` fazem a carroceria |
| `TrainShow` | O trilho, o voo, as luzes, a neve, a cidade em volta e a câmera |
| `TrainTitles` | Barras de cinema, barulhos, o Seu Tonho e o nome |
| `TrainScene` | Música, relógio e a troca com a interface |
| `GiftBoxes` | As caixas no tabuleiro, fora da cena |

A noite vem de `shaders/night.gdshaderinc` (`scene_night` e `scene_lamp`), usada por tudo que fica na mesa; a neve, de `scene_snow`, só onde a peça foi feita com `takes_snow`. Com movimento reduzido a câmera fica em cima e o trem dá a volta sem tremor nem clarão. Há um só clarão.

## Câmera e ritmo

As obras (`Works`) têm uma forma por tipo e crescem com o nível; o último ganha ouro no topo. Ficam inclinadas para a câmera, que olha quase de cima, e tomam o lugar do desenho da casa.

A câmera fica parada sobre o tabuleiro e só se inclina um pouco para a casa que importa: disputa, rua à venda ou em consulta. Acontecimento forte dá um tranco. A rodinha aproxima até 1,6 vez, no ponto do mouse, e o botão direito arrasta; a vista nunca sai do tabuleiro. Os peões andam casa por casa, pulando.

Reação com mais de 2,6 s de atraso é descartada e vira só uma linha de texto. Quem perdeu a dianteira vê o próprio rosto; os outros veem quem cobriu.

**Menos movimento**, nos ajustes: pose estável e câmera quieta. O texto continua igual.

## Menus

![Menu](menu.jpg)

![Sala de espera](sala.jpg)

O menu segue um desenho da pessoa: faixa preta rasgada à esquerda e a cidade à direita, sem personagem. É feito de peças independentes:

| Para mudar | Faça |
|---|---|
| Lugares da cidade | Ponha a imagem 16:9 em `client/art/places/` e escreva uma linha em `client/scripts/menu/places.gd`. O assunto fica à direita, porque a faixa cobre a esquerda |
| Logo e ícone | Troque `client/art/crest.png`, com fundo transparente, e rode `.\dev.cmd art` para refazer o ícone |
| Itens do menu | Uma linha em `_build_verbs`, em `menu_screen.gd`, com texto, ícone, ação e som |
| Forma da faixa preta | A lista `EDGE` em `client/scripts/menu/menu_panel.gd`. Os botões se ajustam sozinhos |
| Créditos | A lista `CLUES` em `client/scripts/dialogs/credits_dialog.gd` |
| Novidades | Uma entrada por versão em `client/scripts/text/changelog.gd`, **obrigatória** em toda atualização |

Os lugares trocam a cada 16 s; um clique no nome passa para o próximo. A sala usa o cartaz vermelho de `look/backdrop.gd`. A granulação de papel fica desligada no menu, porque as artes já têm a delas.

**Créditos** são um quadro de investigação (`EvidenceBoard`): as pistas no meio, o elenco em fotos presas com alfinete, barbante vermelho e o carimbo. Quem passa o mouse numa foto ouve a fala da pessoa.

![Créditos](creditos.jpg)

**Novidades** (`ChangelogDialog`) tem uma aba por versão, com o recado de quem faz o jogo e o que mudou. O botão mostra NOVO até alguém abrir.

![Novidades](novidades.jpg)

**Em cada feriado a tela inicial se veste** (`MenuDecor`), pela data do computador e com o mesmo calendário das regras (`GameClient.season_today`):

| Onde | O quê |
|---|---|
| Atrás do brasão | `brasao`: ramos de pinheiro, fogos, penas, engrenagem... O brasão nunca é alterado |
| Beirada dos dois botões grandes | `borda`: neve, glacê, grama com ovos, lápis de cor... Na partida, também na tecla principal, nas ferramentas e na placa da rodada (`SeasonTrim`) |
| No céu da cidade | `SeasonSky`: neve, fogos, balões, pipas, pétalas. Parado com menos movimento |
| Canto da cidade | os três objetos do feriado, como adesivos |
| Sob o nome do lugar | a saudação do dia, em `client/scripts/text/season_text.gd` |

Nenhum enfeite cobre texto, e os objetos do canto somem quando há um aviso no pé da tela. Para ver uma data qualquer, modo desenvolvedor, em Enfeites de feriado.

![A tela inicial em cada feriado](inicio-festas.jpg)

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

**Gaveta** (`Drawer`): uma ponta da folha fica sempre na tela, para mostrar que há mais. Ela entra sozinha quando há o que ler ou responder (compra minha, depois que o peão chega; proposta para mim; disputa; sabotagem; dívida minha ou comigo; casa clicada) e sai quando acaba. Quem puxa sem motivo a mantém aberta até empurrar. Fechada com algo pendente, a aba fica vermelha. `Desk.reason()` decide o motivo. Com ela fechada, o tabuleiro cresce, e as ferramentas vão para os lados da mensagem de vez, duas e duas; com a folha aberta, ficam numa fila embaixo (`Desk.arrange`).

**Folha da direita** (`Dossier`): o que se lê vem de cima para baixo, as teclas ficam juntas embaixo e o número que importa vai no pé. Se não couber tudo, o desenho da rua sai antes de a folha rolar.

**Sala de espera** (`LobbyScreen`, `CastCard`): seis lugares com a pessoa, o nome e uma tira de cor que diz se está pronta. Embaixo, três folhas: convite, como se vence e a tecla da partida. Convidado vê as mesmas metas, sem poder mudar.

![Fim de jogo](resultado.jpg)

**Fim de jogo** (`ResultPoster`, `StandingRow`): quem venceu fica atrás da faixa preta, onde vão o nome e a frase. Nenhuma letra passa por cima do rosto.

## Trilha e sons

Samba-rock com metais, clima de malandragem e negociata. Tudo original e feito por código, em lá menor, para uma música dar lugar à outra e os sons de menu combinarem com elas.

| Música | Onde | Como é |
|---|---|---|
| `menu` | Menu e fim de jogo | O tema completo: metais, guitarra, surdo, cuíca, assobio |
| `epocas/<feriado>` | Tela inicial e sala de espera, nos 14 feriados | O tema em outro gênero, ver abaixo |
| `lobby` | Sala de espera | O mesmo tema em bossa lenta |
| `match` | Partida | Só o chão: poucas notas, volume baixo, para durar uma hora sem cansar |
| `dispute` | Por cima de `match` | Tamborim, cordas e metais que entram quando alguém disputa uma rua ou sofre sabotagem |

**Em cada feriado o tema muda de gênero**, com ritmo, instrumentos e melodia próprios, em `tools/music/epocas.py`. A partida mantém a música dela, feita para durar uma hora.

| Feriado | Versão |
|---|---|
| Natal | Samba com caixinha de música e guizos, e “Jingle Bells” no fim |
| Ano Novo | Disco com fogos, a valsa da despedida e contagem de relógio |
| Carnaval | Frevo com tuba, apito e coro |
| Páscoa | Cordas beliscadas, clarinete e molas |
| Aniversário da cidade | Valsa de coreto que termina no Parabéns |
| Tiradentes | Viola, sino e cordas |
| Dia do Trabalho | Funk de fábrica: bigorna, vapor e apito de turno |
| Corpus Christi | Procissão com órgão, vozes e sinos |
| Festa Junina | Baião com sanfona, triângulo e zabumba |
| Independência | Desfile com fanfarra e caixas |
| Padroeira e crianças | Ciranda que vira coral |
| Finados | Valsa lenta, sem percussão |
| República | Choro de 1889, com flauta, cavaquinho e pandeiro |
| Consciência Negra | Ijexá com atabaques, berimbau e canto de chamada e resposta |

As citações são de domínio público. Compassos e andamento de cada uma se repetem em `Music.HOLIDAY_SHAPES`: mudou um, mude o outro.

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
