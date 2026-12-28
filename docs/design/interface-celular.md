# Interface no celular

![Porta, sabotagem, tarifa, compra, descarte e jornal](celular.jpg)

O celular joga na mesma sala que o PC e tem de parecer o mesmo jogo: papel velho, tinta grossa, sombra dura, as mesmas cores com os mesmos significados (`docs/design/direcao-visual.md`). Muda a arrumação, feita para uma mão só. Aparelho de referência: iPhone 14, 390×844 pontos.

## Interface nova ou alterada

**Regra do projeto:** nada muda só no PC. Toda tela, janela, botão, texto, evento, carta ou regra nova ou alterada é pensada para PC **e** celular na mesma tarefa.

1. **Decida o lugar nos dois.** Ache a peça do PC na tabela abaixo e o par dela no celular. Peça sem par ganha um lugar próprio, nunca o de outra.
2. **Comando novo?** `client/scripts/net/orders.gd` e `web/js/orders.js`, com os mesmos nomes. Todo comando precisa de um caminho de toque.
3. **Evento novo?** Uma linha em `client/scripts/text/event_text.gd` e em `web/js/events_text.js`; se tem rosto ou cena, em `client/scripts/hud/director.gd` e em `web/js/reactions.js` ou `web/js/ui/event_stage.js`. Decida o nível dele em “O que acontece aparece”.
4. **Texto, carta, personagem, saudação ou letra?** Mude no Godot e rode `.\dev.cmd web-sync`.
5. **Ícone novo?** O mesmo desenho em `client/scripts/look/icons.gd` e `web/js/icons.js`.
6. **Confira a ergonomia** da lista “Regras do polegar”.
7. **Olhe a tela** em 390×844, 844×390 e 390×664 (Safari com barras) e rode `scripts\check-web.ps1`.
8. **Só faz sentido num deles?** Pode, mas com o motivo escrito em `memory/DECISIONS.md`. Hoje: abrir sala, expulsar, modo desenvolvedor, trilha, provocações com fala e o segredo animado são só do PC.

## Onde fica cada peça

| PC (`client/scripts/hud/`) | Celular (`web/js/ui/`) |
|---|---|
| `MyCard`, `RoundPlate`, `MoreKey` | Alto fixo, em `match_screen.js`. O dinheiro nunca sai do lugar |
| `PeopleStrip` | Fila de rostos no alto da Mesa; até três rivais mostram também os títulos |
| `Table`, `BoardFace`, `Centerpiece` | `board_view.js`: o mesmo tampo em SVG, com estação, baralhos, clima, feriado e trem no meio |
| `Dice` | Bandeja ao lado das teclas de zoom, com soma e `DUPLA!` |
| `News` | `journal_sheet.js`: a última linha sob o tabuleiro, com a conta das novas. Um toque abre o Jornal da Mesa |
| `MomentBar`, `Desk` | `turn_bar.js`: recado e no máximo duas teclas, sobre as abas |
| `Director`, `Impact`, `CardReveal`, `FareScene` | `event_stage.js`: ver “O que acontece aparece” |
| `Dossier`, `Drawer`, `Modal` | `modal.js`: folha que sobe do pé e fecha no ×, fora dela ou arrastando |
| Sabotagem, disputa e pausa | `urgent_banner.js`: gaveta junto do polegar, em qualquer aba. Com uma folha aberta, vira o chão dela |
| Câmera que segue a jogada | `board_view.js`: vai até a casa em 350 ms. Mexer com o dedo ou tocar em `100%` pausa; `Vez`, dourada quando ligada, volta a seguir |
| `HandDialog` no descarte | Cartas que deslizam: tocar levanta uma, e só então a tecla confirma |
| `ToolKey` (Negociar, Propostas, Cartas, Banco) | Abas Negócios e Mão e banco |
| `Banter`, `Acting` | `reactions.js`: seis caras, 4 s cada, sem fala |

![Deitado](celular-deitado.jpg)

Deitado, o tabuleiro fica à esquerda, o que se lê e aperta à direita e as abas na beirada do polegar.

## O que acontece aparece

`MobileDirector` (`web/js/ui/event_stage.js`) reparte os eventos públicos em quatro níveis:

| Nível | Quando | Como |
|---|---|---|
| 1. Corte | Sabotagem, oferta coberta, negócio fechado, prisão, imposto, dívida sem dinheiro, garantia perdida, falência, trem | Faixa inclinada com rosto, 1,8 s. Não recebe toque |
| 2. Carta | Sorte ou Revés, carta minha (“Só você vê”), evento da cidade, presente, vantagem ou defesa usada, duelo da tarifa | 3 a 3,5 s, com carimbo do valor. Um toque fecha |
| 3. Sinal | Meu dinheiro mudou; compra, obra, dados ou presente numa casa | Valor que sobe junto ao caixa, um só por pacote, e a casa que acende. 1,1 s |
| 4. Jornal | Tudo | A linha sob o tabuleiro e o Jornal da Mesa, por rodada |

- Níveis 1 e 2 dividem uma fila de dois. Virada tira da fila a carta que não é minha; cena com mais de 6,5 s de espera é descartada.
- Sabotagem recolhe na hora qualquer carta. Quem acabou de perder a dianteira numa disputa não vê corte: só a cara e a gaveta com o relógio.
- Nada começa antes de o peão chegar. Fora da Mesa, só aparece o que é comigo ou com a cidade inteira.
- As caras mudam por 4 s em todo lugar (`web/js/reactions.js`).

## Regras do polegar

- Alvo de toque com 44×44 pontos ou mais. As casas são menores com o tabuleiro inteiro: o toque vale para a casa mais próxima, a ficha tem setas para as vizinhas e há zoom.
- `input`, `select` e `textarea` com letra de 16 px, senão o Safari aproxima a página.
- Bordas seguras por `--top`, `--foot`, `--left` e `--right` (`web/css/tokens.css`). Nada sob o recorte nem sob a barra de início.
- Botão que mudou de sentido ignora toques por 350 ms, e comando enviado trava as teclas até a resposta.
- **No alto só há o que olhar.** Defesa, disputa e jogada ficam embaixo, nunca atrás de aba, folha, corte ou teclado.
- De longe, os nomes das casas somem e os desenhos crescem. De perto, é o contrário.
- Nada depende só de cor nem só de movimento. Com movimento reduzido, o peão troca de casa e as folhas abrem secos.

## Desempenho

| Medida em 28/12/2026 | Valor | Limite |
|---|---|---|
| JS e CSS no pacote, sem compressão | 213,9 KB (JS 169,1 e CSS 44,9) | 240 KB, cobrado em `tools/check_web_contract.py` |
| `santo-andre-web.pak` | 1,54 MB, 174 arquivos | 2 MB |
| Retratos em `web/art/` | 1,20 MB | 3 MB, cobrado em `scripts/check-web.ps1` |
| Letra Trilho dentro do CSS | 7 KB | |
| Pedidos a outros endereços | 0 | 0 |

- `tools/pack_web.py` tira recuo e comentários de JS e CSS. Em `web/` o código continua legível, com uns 32 KB a mais.
- A letra do jogo vai em `web/css/font.css`, gerado de `client/fonts/trilho.ttf`. Assim o servidor não precisa liberar arquivo de fonte. As letras de placa são as do sistema: DIN no iPhone, Bahnschrift no Windows, Roboto Condensed no Android.
- O `<svg>` nasce uma vez por partida. Atualização redesenha só as casas que mudaram; gesto muda só o `viewBox`, uma vez por quadro.
- `patch` (`web/js/dom.js`) não troca o que ficaria igual: o dedo não perde o botão e as imagens não piscam. Se um botão depende de algo que não se vê, como a versão da oferta, escreva isso num atributo `data-`.
- Ao sair da partida, `MatchScreen.stop` para relógios, câmera e animações.
- Movimento só em `transform` e `opacity`. Sem `backdrop-filter`. A granulação é uma imagem parada de 140 px.

## Conferir no iPhone 14

Só um aparelho de verdade responde a estes. Marque um por um:

- [ ] Entrar pelo QR Code na Wi-Fi e, depois, pelo link da internet no 4G ou 5G.
- [ ] Adicionar à Tela de Início: abre em tela cheia, sem nada sob o recorte nem sob a barra de início, em pé e deitado.
- [ ] Letra do jogo nos títulos e DIN nos números.
- [ ] Digitar nome, senha e valor sem a página dar zoom; o teclado não esconde o botão de enviar.
- [ ] Pinça e arrasto sem engasgo; soltar a pinça não abre ficha; um toque abre a casa certa.
- [ ] Jogar os dados e tocar de novo no mesmo ponto: não compra nem encerra sem querer.
- [ ] A câmera segue a jogada; arrastar pausa; `Vez` volta a seguir.
- [ ] Dá tempo de ler cada carta, e um toque nela não aperta mais nada.
- [ ] Receber sabotagem com uma folha e o teclado abertos: a gaveta vermelha aparece logo acima do teclado e a defesa funciona.
- [ ] Disputa de 20 s: cobrir a oferta digitando, com o relógio à vista.
- [ ] Segurando com uma mão, o polegar alcança defesa, jogada e abas.
- [ ] Bloquear a tela por 15 s e voltar: mesma aba, mesmo histórico, mesmo lugar.
- [ ] Ajustes → Acessibilidade → Reduzir Movimento: nada balança.
- [ ] Meia hora de partida: o aparelho não esquenta e a bateria cai pouco.
