# Decisões

As 40 decisões de jogo estão no GDD. Aqui ficam as técnicas, os provisórios e o que falta decidir.

## Técnicas

As que não aparecem aqui, estão em `memory/archive/`: até a D25 em `2026-12-25-decisoes.md` e da D26 à D39 em `2026-12-26-decisoes.md`.

| ID | Data | Escolha | Motivo |
|---|---|---|---|
| D02 | 2026-12-24 | Ferramentas em `.tools/` | Não altera PATH nem o sistema e apaga-se numa pasta. |
| D03 | 2026-12-24 | TCP + JSON com prefixo de tamanho | Jogo de turnos com mensagens abaixo de 2 KB. JSON é inspecionável. Trocar só com medição. |
| D04 | 2026-12-24 | Enviar eventos + visão completa por pessoa | O cliente não repete regras e a reconexão usa o mesmo caminho. |
| D05 | 2026-12-24 | Comando roda numa cópia do estado | Atomicidade por construção. Estado de centenas de bytes. |
| D08 | 2026-12-24 | Servidor escuta só no endereço escolhido | Menor exposição do que escutar em todas as redes. |
| D09 | 2026-12-24 | Instalador por usuário, sem administrador | O firewall pergunta na primeira sala. |
| D13 | 2026-12-24 | Commits com o e-mail `noreply` do GitHub | O repositório é público. |
| D40 | 2026-12-26 | As fichas ficam com o desenho do bairro; sem fotos reais das ruas | A pessoa pediu fotos, não gostou das primeiras e desistiu da ideia. Não refazer sem ela pedir. |
| D41 | 2026-12-26 | Quatro novas trilhas procedurais em loop (`casting`, `crisis`, `endgame`, `victory`) com tons/andamentos distintos, usando apenas estado público da partida | Pedido da pessoa. Geradas em `tools/music/songs.py` e ligadas em `Music`, `CharacterScreen`, `MatchScreen` e `DevPanel`. |
| D42 | 2026-12-26 | Trem de Natal: evento único por partida, com cena de 14,8 s calculada pela batida da música; o servidor para o relógio | Pedido da pessoa. Fica fora de `seasons.json` porque atravessa o Ano Novo (1/12 a 6/1). |
| D43 | 2026-12-26 | Quem oferece honra: promessa por uma volta, dívida se faltar caixa, lance que não supera é recusado, e limites por vez (`talks`) | Pedidos da pessoa: propostas eram usadas para enrolar e para blefar. |
| D44 | 2026-12-26 | Anfitrião expulsa e pode seguir sem esperar; sair por vontade própria tira da partida na hora | Pedido da pessoa. Antes o jogo de quem saía jogava a chave fora e a mesa esperava 60 s por quem não podia voltar. |
| D45 | 2026-12-26 | O modo desenvolvedor também existe no jogo instalado, por cinco cliques nos créditos; troca parte da D17 | Pedido da pessoa. O que protege a partida é o servidor: sala comum recusa, e a sala `dev` só abre neste computador. |
| D46 | 2026-12-26 | Banco empresta sobre as propriedades livres e o histórico (nota de 0 a 100, quatro faixas, espera entre pedidos); caixa não conta mais; protocolo 8 | Pedido da pessoa, que abusou dos empréstimos no fim de uma partida. Só parcela do banco paga no dia melhora a nota, para amigos não combinarem. Troca a regra de 25% do patrimônio. |
| D47 | 2026-12-26 | Na companhia de outra pessoa jogam-se os dados de novo e a soma multiplica a tarifa, com cena 2D de 4,6 s | Pedido da pessoa. Mesma média de antes; choro e dinheiro sobem conforme o número. A vez pulada paga igual. |
| D48 | 2026-12-26 | O Trem de Natal é o trem de aço vermelho da cidade, com o nome CPTÊMI, no lugar da Maria Fumaça | Pedido da pessoa, com fotos de referência. Nome e desenho do jogo, sem o logotipo da empresa. |
| D49 | 2026-12-26 | Cada um dos 14 feriados tem objetos próprios na mesa, em `client/art/season/`; luzes só no Natal | Pedido da pessoa: trocar a cor das luzes era preguiça. Substitui as cores por festa de D27 e D32. Um teste cobra as três peças de cada feriado. |
| D50 | 2026-12-26 | A tela inicial e as teclas da partida também se vestem em cada feriado; no menu vale a data do próprio computador | Pedido da pessoa. O calendário continua só no Rust: a ponte pergunta por `season_of`. |
| D51 | 2026-12-26 | Changelog dentro do jogo, obrigatório em toda atualização, com recado dos desenvolvedores | Ordem da pessoa. `check` e `dist` param sem a entrada; o recado é mostrado a ela antes de publicar. |
| D52 | 2026-12-26 | O tema do jogo tem uma versão por feriado, em outro gênero, na tela inicial e na sala | Pedido da pessoa. A partida mantém a trilha própria, feita para não cansar. Só citações em domínio público. |
| D53 | 2026-12-26 | Rixas entre personagens pela história de cada um, só com os dois na mesa; obrigatórias para personagem novo | Pedido da pessoa, que liberou falas pesadas e de duplo sentido, mais ainda nos SZ Boys, todos adultos. Biel fica fora do duplo sentido. |
| D54 | 2026-12-26 | Foto pequena mostra o rosto inteiro com folga, até o começo do busto | Pedido da pessoa: o zoom antigo cortava o cabelo e o queixo. |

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
