# Decisões

As 40 decisões de jogo estão no GDD. Aqui ficam as técnicas, os provisórios e o que falta decidir.

## Técnicas

| ID | Data | Escolha | Motivo |
|---|---|---|---|
| D01 | 2026-12-24 | Godot 4.7.2 com godot-rust 0.5.6 (`api-4-7`), não 4.8 | O 0.5.6 cobre a API até a 4.7. A 4.8 tinha duas semanas. |
| D02 | 2026-12-24 | Ferramentas em `.tools/` | Não altera PATH nem o sistema e apaga-se numa pasta. |
| D03 | 2026-12-24 | TCP + JSON com prefixo de tamanho | Jogo de turnos com mensagens abaixo de 2 KB. JSON é inspecionável. Trocar só com medição. |
| D04 | 2026-12-24 | Enviar eventos + visão completa por pessoa | O cliente não repete regras e a reconexão usa o mesmo caminho. |
| D05 | 2026-12-24 | Comando roda numa cópia do estado | Atomicidade por construção. Estado de centenas de bytes. |
| D06 | 2026-12-24 | Sem crate `banking` por enquanto | O GDD põe banco em `economy`. Separar quando houver crédito. |
| D07 | 2026-12-24 | `net-client` separado da ponte | Os testes usam o mesmo cliente do jogo sem abrir o Godot. |
| D08 | 2026-12-24 | Servidor escuta só no endereço escolhido | Menor exposição do que escutar em todas as redes. |
| D09 | 2026-12-24 | Instalador por usuário, sem administrador | O firewall pergunta na primeira sala. |
| D10 | 2026-12-24 | Licença MIT no código | Proposta do GDD. |
| D11 | 2026-12-24 | Identidade “cartaz de oferta” | Destaca a negociação, que é o centro do jogo. |
| D12 | 2026-12-24 | Fonte, modelos e sons gerados por código | Sem licença de terceiros e refeitos com um comando. |
| D13 | 2026-12-24 | Commits com o e-mail `noreply` do GitHub | O repositório é público. |
| D14 | 2026-12-24 | Oito personagens fixos; protocolo 4 envia só o índice | Pedido da pessoa: dá para desenhar bem cada um. |
| D15 | 2026-12-24 | Só o tabuleiro em 3D; a cidade dos bairros foi apagada | Pedido da pessoa: menos carregado, o resto 2D. Recupera-se pelo git. |
| D16 | 2026-12-24 | Seis personagens, com a arte das pranchas da pessoa; estilo gibi em papel velho | Rosto desenhado em código foi rejeitado quatro vezes. Substitui os oito da D14; protocolo 4 mantido, porque nunca foi publicado. |
| D17 | 2026-12-25 | Modo desenvolvedor sobre o servidor real, com sala `dev` só local e só em debug; protocolo 4 mantido | Testa as regras verdadeiras em vez de uma imitação. Mensagem nova, que servidor comum recusa. |
| D18 | 2026-12-25 | Aluguel mantido; empréstimo passa a até 12 parcelas e 25% do patrimônio | Simulação: 2,9 de 3 falências vinham da parcela do banco e quase nenhuma do aluguel. Baixar o aluguel só alongava a partida. |
| D19 | 2026-12-25 | Trilha e sons de menu originais, sintetizados em Python; Ogg gravado pelo próprio Godot | Pedido da pessoa. Sem licença de terceiros, sem baixar programa, e o git guarda 5 MB em vez de 50. |
| D20 | 2026-12-25 | Parcela entre amigos calculada pelo valor, prazo e juros no total; antes a pessoa digitava a parcela | Retorno do primeiro jogo real: ninguém entendia. O protocolo segue igual, o cliente faz a conta e o servidor confere. |
| D21 | 2026-12-25 | Ruas Nápoli, Baependi e Visconde de Mauá e a empresa Nova Limp no tabuleiro, nos preços de quem saiu; protocolo 5 | Pedido da pessoa. O setor `auto` virou `cleaning`, que a 0.3.0 não entende: a recusa clara é melhor que uma partida quebrada. |
| D22 | 2026-12-25 | Logo única: o brasão branco no preto, também no ícone (`tools/build_icon.gd`) | Pedido da pessoa. Substitui a logo colorida e o ícone “SA”. |
| D23 | 2026-12-25 | Folha da direita em gaveta, com ponta visível; zoom de até 1,6 vez | Pedido da pessoa: a folha ocupava a tela toda hora. Vale só para a tela, o protocolo não muda. |
| D24 | 2026-12-25 | Vez e carteira num cartão só, no alto à esquerda; a gaveta ocupa a altura toda | Pedido da pessoa. Quem joga sai da lista, que segue a ordem depois dele. |
| D25 | 2026-12-25 | Pranchas novas ampliadas 4× com o Real-ESRGAN antes do recorte | A pessoa pediu recorte melhor e mais resolução, e aprovou baixar o programa. Ele só amplia; ninguém é redesenhado. |
| D26 | 2026-12-25 | SZ Boys: nove personagens secretos, liberados por um código no menu, com voz própria | Pedido da pessoa. O servidor aceita 22 personagens, mas nunca sorteia um secreto. Só “SZ Boys” aparece no jogo, como nas artes. |
| D27 | 2026-12-25 | Luzes desfocadas na borda da mesa: Natal 1/12 a 26/12, Ano Novo 27/12 a 6/1, pela data do computador; vinheta suave o ano todo | Pedido da pessoa, que trocou os enfeites 3D por isto. Os dias exatos são provisórios, em `season.gd`. |
| D28 | 2026-12-25 | Ponto da Esfirra no lugar da Química Guarará, mesmo preço; setor `chemical` virou `food` | Pedido da pessoa. Ainda protocolo 5, que não tinha sido publicado. |

## Provisórias (trocar exige só decidir)

| Assunto | Usado hoje | Onde |
|---|---|---|
| Salário, aluguel, impostos, preços, prazo e limite de crédito | Ver arquivos | `data/economy/rules.json`, `data/board/santo-andre.json` |
| Dados | Dois, sem duplas | `crates/gameplay/src/game/turn.rs` |
| Tempo de turno | Sem limite | — |
| Metas de uma sala nova | 45 min | `data/economy/rules.json` |
| Empate no patrimônio | Mais ruas; depois, quem joga por último | `crates/gameplay/src/game/victory.rs` |
| Duas metas no mesmo instante | Bairros antes de patrimônio | `crates/gameplay/src/game/victory.rs` |
| Dono indeciso após a disputa | Sem limite; a mesa continua | `crates/contracts/src/negotiation.rs` |
| Propostas abertas por pessoa | 3 | `crates/gameplay/src/game/negotiation.rs` |
| Caixa do falido | Vai ao credor | `crates/gameplay/src/game/turn.rs` |
| Ausente insolvente | Desiste 5 min após a queda | `crates/server/src/room/play.rs` |
| Pausa por queda | 60 s somados por pessoa e partida | `crates/server/src/room/seat.rs` |
| Renderizador | Compatibility | `client/project.godot` |
| Cores, ritmos e parte das frases do elenco | Seis, ver direção visual | `client/scripts/look/cast.gd` |

## Em aberto (decisão da pessoa)

- Garantias antes da falência: avaliação, excedente e ordem dos credores. **Bloqueia a fase 6.**
- Destino dos bens de quem for removido por votação.
- Duplas, fiança, saída da prisão, tempo de turno e momento de construir.
- Direito de construir quando o investidor vende; autorização com lote ainda no banco.
- Janela de 10 s também para cartas, crédito, fiança e doação? Quem decide em permuta com vários donos?
- Oito bairros, 24 ruas e quatro companhias, com fontes. Nada em `data/` é pesquisa imobiliária.
- Sociedades e créditos em atraso no patrimônio final.
- Conferir a meta só no fim da rodada, para não favorecer quem começa?
- Rede virtual recomendada ao grupo. O jogo aceita qualquer uma.
- Saldo dedutível: caixa inicial igual e movimentos públicos permitem somar o saldo alheio. Aceitar, ou esconder valores?
