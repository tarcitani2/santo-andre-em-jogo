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

## Provisórias (trocar exige só decidir)

| Assunto | Usado hoje | Onde |
|---|---|---|
| Salário, aluguel, impostos, preços | Ver arquivos | `data/economy/prototype.json`, `data/board/prototype.json` |
| Dados | Dois, sem duplas | `crates/gameplay/src/game/turn.rs` |
| Tempo de turno | Sem limite | — |
| Metas de uma sala nova | 45 min | `data/economy/prototype.json` |
| Empate no patrimônio | Mais ruas; depois, quem joga por último | `crates/gameplay/src/game/victory.rs` |
| Duas metas no mesmo instante | Bairros antes de patrimônio | `crates/gameplay/src/game/victory.rs` |
| Dono indeciso após a disputa | Sem limite; a mesa continua | `crates/contracts/src/negotiation.rs` |
| Propostas abertas por pessoa | 3 | `crates/gameplay/src/game/negotiation.rs` |
| Caixa do falido | Vai ao credor | `crates/gameplay/src/game/turn.rs` |
| Ausente insolvente | Desiste 5 min após a queda | `crates/server/src/room/play.rs` |
| Pausa por queda | 60 s somados por pessoa e partida | `crates/server/src/room/seat.rs` |
| Renderizador | Compatibility | `client/project.godot` |
| Personagens | Seis prontos, sem editor de aparência | `client/scripts/look/cast.gd` |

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
