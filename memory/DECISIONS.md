# Decisões

As 40 decisões de jogo estão no GDD. Aqui ficam as técnicas, os provisórios e o que falta decidir.

## Técnicas

As que não aparecem aqui, até a D25, estão em `memory/archive/2026-12-25-decisoes.md`.

| ID | Data | Escolha | Motivo |
|---|---|---|---|
| D02 | 2026-12-24 | Ferramentas em `.tools/` | Não altera PATH nem o sistema e apaga-se numa pasta. |
| D03 | 2026-12-24 | TCP + JSON com prefixo de tamanho | Jogo de turnos com mensagens abaixo de 2 KB. JSON é inspecionável. Trocar só com medição. |
| D04 | 2026-12-24 | Enviar eventos + visão completa por pessoa | O cliente não repete regras e a reconexão usa o mesmo caminho. |
| D05 | 2026-12-24 | Comando roda numa cópia do estado | Atomicidade por construção. Estado de centenas de bytes. |
| D08 | 2026-12-24 | Servidor escuta só no endereço escolhido | Menor exposição do que escutar em todas as redes. |
| D09 | 2026-12-24 | Instalador por usuário, sem administrador | O firewall pergunta na primeira sala. |
| D13 | 2026-12-24 | Commits com o e-mail `noreply` do GitHub | O repositório é público. |
| D26 | 2026-12-25 | SZ Boys: nove personagens secretos, liberados por um código no menu, com voz própria | Pedido da pessoa. O servidor aceita 22 personagens, mas nunca sorteia um secreto. Só “SZ Boys” aparece no jogo, como nas artes. |
| D27 | 2026-12-25 | Luzes desfocadas na borda da mesa: Natal 1/12 a 26/12, Ano Novo 27/12 a 6/1, pela data do computador; vinheta suave o ano todo | Pedido da pessoa, que trocou os enfeites 3D por isto. Os dias exatos são provisórios, em `season.gd`. |
| D28 | 2026-12-25 | Ponto da Esfirra no lugar da Química Guarará, mesmo preço; setor `chemical` virou `food` | Pedido da pessoa. Ainda protocolo 5, que não tinha sido publicado. |
| D29 | 2026-12-25 | Uma obra por turno e só ao parar de novo na própria rua; caixa inicial de R$ 1 mi; janela de 20 s com 15 s garantidos após cada lance; pular quem passa de 3 min por voto da maioria | Pedidos de quem jogou a 0.4.0. Protocolo 6. |
| D30 | 2026-12-25 | Até 8 pessoas, e dá para entrar com a partida andando | Pedido da pessoa. Quem chega começa com o caixa inicial. |
| D31 | 2026-12-25 | Falência: o banco paga metade da cotação e todas as dívidas na mesma proporção | Pedido da pessoa. A metade é provisória (`estate_sale`), igual à revenda de obra. |
| D32 | 2026-12-25 | Feriados em `data/cards/seasons.json`, com cartas, evento e luzes; a data vem do anfitrião | Pedido da pessoa. As regras continuam sem ler relógio. |
| D33 | 2026-12-25 | Imagens em WebP e memória controlada por `Cast`, no lugar de BC7 com tudo carregado na abertura | Pedido de diminuir o jogo: o pacote caiu de 375 para uns 60 MB. |
| D34 | 2026-12-25 | Atualização por pedaços, a partir da release do GitHub, com um programa próprio só para trocar os arquivos | Pedido da pessoa. Sem servidor nem dependência nova. A confiança é a do HTTPS do GitHub: não há assinatura própria. |
| D35 | 2026-12-25 | A ferrovia virou CPTÊMI, e quem cai no imposto diz “Faz o L” | Pedidos da pessoa. É a única ocasião em que todos usam a mesma fala. |
| D36 | 2026-12-25 | Licença acaba quando uma das duas ruas muda de dono; preços pela metade, aluguel de 25% e tarifa de companhia de 5% do preço por ponto | Pedidos da pessoa. Na simulação, quem caía numa rua livre não tinha dinheiro em 73% das vezes na 0.5.0; agora 46%, como na 0.4.0. |
| D37 | 2026-12-25 | Sorteio visível de quem começa, no lugar do anfitrião sempre | Pedido da pessoa. O servidor gira a ordem da mesa; o cliente só conta. |
| D38 | 2026-12-25 | Venda ao banco por metade, na própria vez, e parcelas adiantadas sem desconto; protocolo 7 | Pedidos da pessoa. A 0.5.0 não entende os eventos novos, então recusa e oferece a atualização. |
| D39 | 2026-12-25 | As quatro ferramentas dos lados da mensagem de vez, duas e duas; com a ficha aberta, numa fila embaixo | Pedido da pessoa, com desenho. Ver `Desk.arrange`. |
| D40 | 2026-12-26 | As fichas ficam com o desenho do bairro; sem fotos reais das ruas | A pessoa pediu fotos, não gostou das primeiras e desistiu da ideia. Não refazer sem ela pedir. |
| D41 | 2026-12-26 | Quatro novas trilhas procedurais em loop (`casting`, `crisis`, `endgame`, `victory`) com tons/andamentos distintos, usando apenas estado público da partida | Pedido da pessoa. Geradas em `tools/music/songs.py` e ligadas em `Music`, `CharacterScreen`, `MatchScreen` e `DevPanel`. |
| D42 | 2026-12-26 | Trem de Natal: evento único por partida, com cena de 14,8 s calculada pela batida da música; o servidor para o relógio | Pedido da pessoa. Fica fora de `seasons.json` porque atravessa o Ano Novo (1/12 a 6/1). |
| D43 | 2026-12-26 | Quem oferece honra: promessa por uma volta, dívida se faltar caixa, lance que não supera é recusado, e limites por vez (`talks`) | Pedidos da pessoa: propostas eram usadas para enrolar e para blefar. |
| D44 | 2026-12-26 | Anfitrião expulsa e pode seguir sem esperar; sair por vontade própria tira da partida na hora | Pedido da pessoa. Antes o jogo de quem saía jogava a chave fora e a mesa esperava 60 s por quem não podia voltar. |
| D45 | 2026-12-26 | O modo desenvolvedor também existe no jogo instalado, por cinco cliques nos créditos; troca parte da D17 | Pedido da pessoa. O que protege a partida é o servidor: sala comum recusa, e a sala `dev` só abre neste computador. |

## Provisórias (trocar exige só decidir)

| Assunto | Usado hoje | Onde |
|---|---|---|
| Salário, aluguel, impostos, preços, prazo e limite de crédito | Ver arquivos | `data/economy/rules.json`, `data/board/santo-andre.json` |
| Dados | Dois, sem duplas | `crates/gameplay/src/game/turn.rs` |
| Tempo de turno | Sem limite; a mesa pode pular depois de 3 min | `crates/server/src/room/votes.rs` |
| Metas de uma sala nova | 45 min | `data/economy/rules.json` |
| Empate no patrimônio | Mais ruas; depois, quem joga por último | `crates/gameplay/src/game/victory.rs` |
| Duas metas no mesmo instante | Bairros antes de patrimônio | `crates/gameplay/src/game/victory.rs` |
| Dono indeciso após a disputa | Sem limite; a mesa continua | `crates/contracts/src/negotiation.rs` |
| Propostas abertas por pessoa | 3 | `crates/gameplay/src/game/negotiation.rs` |
| Compra pelo banco, em vida ou na falência | 50% da cotação | `data/economy/rules.json` |
| Ausente insolvente | Desiste 5 min após a queda | `crates/server/src/room/play.rs` |
| Pausa por queda | 60 s somados por pessoa e partida | `crates/server/src/room/seat.rs` |
| Renderizador | Compatibility | `client/project.godot` |
| Cores, ritmos e parte das frases do elenco | Seis, ver direção visual | `client/scripts/look/cast.gd` |

## Em aberto (decisão da pessoa)

- Garantias antes da falência: avaliação, excedente e ordem dos credores. **Bloqueia a fase 6.**
- Destino dos bens de quem for removido por votação.
- Duplas, fiança e saída da prisão.
- Autorização com lote ainda no banco.
- Janela de disputa também para cartas, crédito, fiança e doação? Quem decide em permuta com vários donos?
- Imposto de R$ 250 mil pesa mais que o salário da volta. Com R$ 100 mil, a chance simulada de alguém zerar até a rodada 12 cai de 27% para 8%.
- Oito bairros, 24 ruas e quatro companhias, com fontes. Nada em `data/` é pesquisa imobiliária.
- Sociedades e créditos em atraso no patrimônio final.
- Conferir a meta só no fim da rodada, para não favorecer quem começa?
- Rede virtual recomendada ao grupo. O jogo aceita qualquer uma.
- Saldo dedutível: caixa inicial igual e movimentos públicos permitem somar o saldo alheio. Aceitar, ou esconder valores?
