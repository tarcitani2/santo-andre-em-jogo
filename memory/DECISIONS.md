# Decisões

As 40 decisões de jogo estão no GDD. Aqui ficam as técnicas, os provisórios e o que falta decidir.

## Técnicas

As que não aparecem aqui, estão em `memory/archive/`: até a D25 em `2026-12-25-decisoes.md`, da D26 à D39 em `2026-12-26-decisoes.md` e da D40 à D54 em `2026-12-28-decisoes.md`.

| ID | Data | Escolha | Motivo |
|---|---|---|---|
| D02 | 2026-12-24 | Ferramentas em `.tools/` | Não altera PATH nem o sistema e apaga-se numa pasta. |
| D03 | 2026-12-24 | TCP + JSON com prefixo de tamanho | Jogo de turnos com mensagens abaixo de 2 KB. JSON é inspecionável. Trocar só com medição. |
| D04 | 2026-12-24 | Enviar eventos + visão completa por pessoa | O cliente não repete regras e a reconexão usa o mesmo caminho. |
| D05 | 2026-12-24 | Comando roda numa cópia do estado | Atomicidade por construção. Estado de centenas de bytes. |
| D08 | 2026-12-24 | Servidor escuta só no endereço escolhido | Menor exposição do que escutar em todas as redes. |
| D09 | 2026-12-24 | Instalador por usuário, sem administrador | O firewall pergunta na primeira sala. |
| D13 | 2026-12-24 | Commits com o e-mail `noreply` do GitHub | O repositório é público. |
| D55 | 2026-12-28 | Cross-play mobile via PWA (ES2022 Modules puro, sem Node/npm) + HTTP/1.1 e WebSocket RFC 6455 em Rust puro no `santo-andre-server` (porta `40241`) | Zero custo de licença Apple/Play, zero dependências externas novas, mesmo protocolo JSON 8 e mesma `Room` para PC e celular. |
| D56 | 2026-12-28 | Túnel `cloudflared` sob demanda (pinado `2026.12.2`, conferido por SHA-256) e QR Code offline em Rust puro (`qr.rs`) no host Godot | Resolve HTTPS/WSS exigido pelo Safari iOS sem abrir porta no roteador e sem engordar o instalador principal. |
| D57 | 2026-12-28 | Interface web distribuída no arquivo plano `santo-andre-web.pak` (`SAWEB001`, sem compressão interna, arte/ícones primeiro) | Mantém compatibilidade direta com o auto-atualizador da v0.6.0 (que aceita até 30 arquivos planos sem `/`) e melhora deduplicação em blocos de 256 KB. |
| D58 | 2026-12-28 | Toda interface nova ou alterada é pensada para PC e celular na mesma tarefa | Pedido da pessoa. Regra em `AGENTS.md`, roteiro em `docs/design/interface-celular.md`. |
| D59 | 2026-12-28 | Letra Trilho dentro do CSS (`tools/sync_web_catalog.py`), em vez de liberar arquivo de fonte no servidor | 7 KB, sem mexer em `web.rs` nem depender de internet. |
| D60 | 2026-12-28 | `tools/pack_web.py` tira recuo e comentários de JS e CSS | Cabe no limite de 240 KB sem Node nem código espremido. Para o empacotamento se a leitura simples puder errar. |
| D61 | 2026-12-28 | No celular, defesa e disputa ficam junto do polegar, e a câmera segue a jogada | Pedido da pessoa. No alto, uma mão só não alcança; de longe, as casas não se leem. |
| D62 | 2026-12-28 | O link da internet só é mostrado depois que este PC consegue abri-lo (`TunnelWatch`) | A Cloudflare entrega o endereço minutos antes de ele existir no DNS, e quem tenta cedo só vê erro. |
| D63 | 2026-12-28 | `door.rs` limita estranhos por origem: 5 senhas erradas e depois 1 a cada 30 s; expulso espera 10 min; 2 lugares abandonados por partida | Auditoria. Pela internet, todos da mesma casa contam como um. Números provisórios. |
| D64 | 2026-12-28 | “Abrir sala” escolhe a rede que tem internet e pode pedir o link já na abertura. Abrir a sala só existe no PC, então nada muda na web | A pessoa abriu na rede do VirtualBox e esperou mais de 10 min pelo link. Só a rede trocada à mão é lembrada. |
| D65 | 2026-12-28 | Ponto de encontro próprio (`ponto/`, Cloudflare Workers) como caminho principal do link; o túnel vira reserva | Pedido da pessoa: só ela configura. O link gratuito demorava ou não abria. Link fixo por PC, para o ícone do celular continuar valendo. Node só é preciso para publicar o ponto. |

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
| Pagamento que muda a cara de alguém no celular | R$ 100 mil ou mais | `HEAVY_CENTS`, em `reactions.js` da web |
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
