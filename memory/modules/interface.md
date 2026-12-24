# Cliente Godot
> Telas, cidade 3D, personagens, ponte GDExtension e textos em português

- Arquivos: `client/`, `crates/godot-bridge/`, `tools/`
- Testes: `client/scripts/diagnostics/e2e_driver.gd`, `scripts/e2e.ps1`, `crates/protocol/tests/translations.rs`
- GDD: Abrir uma sala; Cidade e personagens

## Como funciona

`main.gd` liga os sinais de `GameClient` (ponte Rust) às telas e ao `Stage`, o mundo 3D único atrás de todas elas. `MatchData` dá leitura tipada do que o servidor mandou. A ponte converte JSON em dicionários preservando inteiros; por isso o JSON do Godot não é usado.

| Pasta em `client/scripts/` | Conteúdo |
|---|---|
| `world/` | `Stage` (luz, câmera), `Town`, `Traffic`, `Figure` (pessoas e poses), `MeshKit` (malhas por código) |
| `match/` | `BoardView`, cartazes, contagem, dados, balões, diálogo de oferta |
| `look/` | Paleta, elenco, retratos, preferências locais |
| `text/` | Mensagens, eventos e provocações (`Banter`) |

## Cuidados

- Estado na tela é sempre o último recebido. Som, gesto e fala podem atrasar até o peão chegar.
- Animação presa ao próprio nó (`pawn.create_tween`), senão sobrevive à saída.
- Sair só por `main.quit_game`: o motor precisa de um ciclo para soltar os sons.
- Emitir sinal da ponte permite reentrada, mas não guarde referência a `connection` entre emissões.
- Dinheiro só por `GameClient.format_money` e `GameClient.short_money`.
- Roteiro ponta a ponta: espere só estados que duram. Um passageiro pode sumir entre dois quadros.
- Visual novo segue `docs/design/identidade-visual.md`.

## Falta

Editor de aparência, humor por situação financeira, clima dos eventos, descoberta de salas na lista.
