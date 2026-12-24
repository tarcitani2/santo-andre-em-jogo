# Direção visual

![Alguém cobriu a oferta](disputa.jpg)

**Ideia: tinta e papel.** Tudo o que vale na mesa é papel: título, contrato, cobrança, carta. A cidade é desenhada a tinta. Quando alguém interrompe um negócio, um rosto enorme rasga a cena e grita, mas o papel com o valor e o relógio continua parado no lugar.

As imagens vêm do cliente com dados de exemplo. Partiu do manual em papel, tinta e recortes feito pela pessoa com outro assistente (24/12/2026). O que mudou está no fim.

## Cores

| Nome no código | Valor | Significa |
|---|---|---|
| `INK` | `#141625` | Contorno, texto e fundo dos rótulos |
| `PAPER` | `#FFF3DA` | Onde se lê |
| `SLATE` | `#343853` | Sombra dura e teclas em repouso |
| `CLOCK` | `#FFD34D` | A jogada da pessoa e o relógio |
| `STRIKE` | `#FF493B` | Interrupção: lance por cima, sabotagem, grito |
| `SIGNED` | `#5DE2CE` | Confirmado pelo servidor, defesa e foco do teclado |
| `DEBT` | `#A31C32` | Vencido ou sem volta |
| `TRANSIT` | `#98C8FF` | Informação neutra, companhias, município |

Cor nunca trabalha sozinha: dono tem inicial, bairro tem pictograma, estado tem texto.

## Letras

- **Trilho**, fonte própria (`tools/build_font.gd`): letras maciças com cortes inclinados. Nome de lugar, título e grito.
- **Bahnschrift**, a letra de sinalização do Windows: valores, botões e texto. Reserva: Segoe UI.
- **Placa de rua**: igual à placa azul real de Santo André. “Rua” pequeno, nome grande, filete branco, bairro à direita.

A marca do jogo são três barras inclinadas, `///`: aparecem no logotipo, no verso das cartas, no contrato e atrás de cada retrato.

## A tela da partida

![Vez da pessoa](partida.jpg)

| Lugar | O que mora ali | Regra |
|---|---|---|
| Moldura | As 40 casas do tabuleiro | Tocar numa casa abre o título. A casa em foco sai da fila, inclinada |
| Janela | A cidade em 3D, com etiqueta do lugar, prazo e as pessoas no rodapé | Só aqui acontecem reação, dados e carta |
| Coluna direita | Carteira, ferramentas e **um papel por vez** | O papel mais urgente ganha: sabotagem, disputa, proposta, cobrança, título |
| Pé da coluna | Relógio e botão principal | Nunca saem do lugar nem tremem |

Botão que acabou de mudar de sentido não aceita clique por 0,35 s. Uma proposta recebida na própria vez traz os botões dela no papel, para ninguém aceitar um negócio ao tentar lançar os dados.

## Personagens

![Ficha do personagem](personagem.jpg)

Nove escolhas: pele, rosto, cabelo, cor do cabelo, barba, roupa, calçado, acessório e **temperamento**, além da cor da pessoa. O mesmo desenho (`Bust`) serve ao retrato, ao grito e à cabeça do boneco na rua.

| Temperamento | Como reage |
|---|---|
| Explosivo | Quase sem espera, treme, solta fumaça |
| Dramático | Estica o pescoço e chora |
| Debochado | Demora, sorri de lado, sua frio |
| Avoado | Pisca, percebe tarde, olhos em espiral |

`Acting` liga 19 ocasiões a 5 sentimentos; cada sentimento tem um pico por temperamento. Antecipação, golpe, pausa e volta somam 2 s. Só evento público vira cena: o rosto nunca entrega saldo nem carta.

**Falas** (`Lines`): educada, leve (padrão) ou sem filtro. Cada computador escolhe a sua. O palavrão mais forte só volta depois de 45 s. Ofensa de identidade não entra em nenhum nível.

## Câmera e ritmo

| Situação | Plano |
|---|---|
| Alguém anda ou joga | Acompanha a pessoa por dentro do circuito, com o bairro ao fundo |
| Rua à venda ou em consulta | Aproxima do lote e da placa |
| Disputa | Desce à altura dos olhos: dono no meio, compradores dos lados, céu vermelho |
| Evento municipal | Vista aberta da cidade por 4 s |
| Menu e sala | Passeio de 8 s em cada um dos 8 bairros |

Longe demais é corte, não voo. Um golpe de câmera por acontecimento forte, depois repouso. Reação com mais de 2,6 s de atraso é descartada e vira só uma linha de texto. Quem perdeu a dianteira vê o próprio rosto; os outros veem quem cobriu.

**Menos movimento**, nos ajustes: pose estável, câmera quieta, hora do dia fixa. O texto continua igual.

## Cidade

Oito bairros reconhecíveis pelo marco, não pela placa: ver [Bairros e ruas](../game-design/bairros-e-ruas.md). Pintura em três degraus de luz (`papel.gdshader`), contorno pela dobra da profundidade (`tinta.gdshader`), céu em faixas (`ceu.gdshader`), vidros que acendem à noite. O papel da interface não muda com a hora.

## O que ficou diferente da referência

| Referência | Aqui | Motivo |
|---|---|---|
| Moldura só para consulta | Moldura o tempo todo | Dá para achar qualquer rua sem trocar de tela |
| Impact ou Anton nos títulos | Fonte própria | Identidade e licença do projeto |
| Personagem 2D separado do 3D | Cabeça desenhada colada no boneco | É a mesma pessoa em toda parte |
| Texto do grito fixo | Fala por ocasião, com três níveis | Repetir a piada mata a piada |
| Paço, calçadão, Paranapiacaba e Parque Central | Oito bairros inteiros | O tabuleiro tem 24 ruas reais |

## Como refazer

`.\dev.cmd art` recria fonte, ícone e sons a partir de `tools/`. O resto nasce em código, em `client/scripts/`. Tudo é do projeto, licença MIT, sem arquivo de terceiros.
