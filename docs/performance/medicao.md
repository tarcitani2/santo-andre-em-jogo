# Medição de desempenho

Meta do GDD: 60 FPS, ou 16,7 ms por quadro. **Ainda não atingida nem negada**: falta escolher e medir o notebook de referência com vídeo integrado.

## Como medir

| O quê | Comando | Olhar |
|---|---|---|
| Quadros, chamadas de desenho e memória | `.\dev.cmd e2e -Windowed` | Linhas `FRAME_MS` (sem limite de FPS) |
| Regras sem interface | `.\dev.cmd simulate 1000 4` | Partidas por segundo |
| Onde o quadro gasta tempo | `.\dev.cmd editor`, aba Depurador → Perfilador | Funções acima de 1 ms |

Anote sempre máquina, resolução, compilação (debug ou release) e quantas janelas estavam abertas.

## Medições

24/12/2026 · Ryzen 7 5800X3D, RX 5700 XT, 1280×720, Compatibility, extensão em debug, três janelas ao mesmo tempo, tabuleiro de 12 casas:

| Medida | Resultado |
|---|---|
| Quadro p50 / p95 / p99 | 1,7 / 2,1 a 2,4 / 3,5 ms, com cidade, trânsito e personagens (antes, 0,5 a 0,8 / 1,4 / 1,8 a 5,1) |
| Pior quadro (montagem da cena) | 65 ms |
| Chamadas de desenho | 337 |
| Memória do Godot | 62 MB |
| Simulação, 4 jogadores, release | 556 partidas/s, limite de 400 turnos |
| Maior mensagem com 2 jogadores | 1,9 KB |

É uma placa dedicada. Não diz nada sobre notebooks.

## Decisões já tomadas

- Materiais reaproveitados por cor e blocos do centro num único `MultiMesh`.
- Servidor sem ciclo fixo: acorda só com mensagem ou prazo.
- Uma travessia da ponte por mensagem recebida, não por quadro.

LOD, oclusão e carregamento assíncrono esperam a cidade real e uma medição que os justifique.
