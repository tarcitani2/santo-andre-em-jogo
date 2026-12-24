# Cliente Godot
> Telas, HUD, cidade 3D, personagens, ponte GDExtension e textos em português

- Arquivos: `client/`, `crates/godot-bridge/`, `tools/`
- Testes: `client/scripts/diagnostics/e2e_driver.gd`, `scripts/e2e.ps1`, `crates/protocol/tests/translations.rs`
- Visual: `docs/design/direcao-visual.md`

## Como funciona

`main.gd` liga os sinais de `GameClient` (ponte Rust) às telas. A cidade (`Stage`) é uma só e aparece por `CityWindow`: tela cheia nos menus, janela dentro da moldura na partida. `MatchData` lê o que o servidor mandou; `Orders` envia intenções. A ponte converte JSON preservando inteiros; por isso o JSON do Godot não é usado.

| Pasta em `client/scripts/` | Conteúdo |
|---|---|
| `screens/` | Menu, ficha do personagem, sala, partida, resultado |
| `hud/` | `Ring` (moldura), `Desk` (papel e ação), `Director` (evento vira cena), `Impact` (rosto e grito), `Paper` |
| `dialogs/` | Negociação (`TradeDialog`), banco, cartas, obras, pessoa, ajustes |
| `actor/` | `Bust` desenha, `Acting` dá tempo e sentimento, `Lines` as falas |
| `world/` | `Stage` (câmera e luz), `Street`, `Scenery` (bairros), `Figure` |
| `look/` | Paleta, aparência, retratos, pictogramas, preferências |
| `match/`, `net/`, `text/` | Dados e cartas, comandos, textos |

## Cuidados

- O papel mostra sempre o último estado. Câmera, som e rosto podem atrasar; `Director` descarta o que ficou velho.
- Papel e ação são escolhidos em separado (`_choose_paper`, `_choose_actions`). Proposta recebida nunca toma o botão principal.
- Desenho que muda pouco vai em `Stamp`. Sem ele a moldura custa milhares de chamadas por quadro.
- `Bust` custa cerca de 2 ms: redesenhe só quando o rosto muda.
- Lambda do GDScript guarda o valor da variável local no momento em que nasce.
- Animação presa ao próprio nó, senão sobrevive à saída.
- Sair só por `main.quit_game`: o motor precisa de um ciclo para soltar os sons.
- Valor exato vem do servidor (obra, parcela, fiança). O cliente só formata com `GameClient.format_money`.
- Roteiro ponta a ponta: espere só estados que duram e `desk.is_quiet()` falso.
