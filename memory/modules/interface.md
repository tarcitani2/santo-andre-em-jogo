# Cliente Godot
> Telas, tabuleiro 3D, ponte GDExtension e textos em português

- Arquivos: `client/`, `crates/godot-bridge/`
- Testes: `client/scripts/diagnostics/e2e_driver.gd`, `scripts/e2e.ps1`, `crates/protocol/tests/translations.rs`
- GDD: Abrir uma sala; Cidade e personagens

## Como funciona

`main.gd` liga os sinais de `GameClient` (ponte Rust) às telas `menu`, `lobby` e `match`. `MatchData` dá leitura tipada do que o servidor mandou. A ponte converte JSON em dicionários preservando inteiros; por isso o JSON do Godot não é usado.

`BoardView` monta qualquer tabuleiro a partir dos dados. Animação nunca atrasa nem muda resultado. A câmera segue o peão da vez.

## Cuidados

- Emitir sinal da ponte permite reentrada, mas não guarde referência a `connection` entre emissões.
- Botões de ação travam até o servidor responder.
- Dinheiro só por `GameClient.format_money` e `GameClient.short_money`.
- O contador da janela é local e para quando a sala pausa.
- Script novo com `class_name` precisa de importação: `.\dev.cmd build`.

## Provisório

Visual inteiro: placa de rua, papel de contrato, peões simples e blocos no centro. Renderizador Compatibility até medir em notebook com vídeo integrado.
