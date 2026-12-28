# Estado atual

**27/12/2026 · Santo André em Jogo · branch `fix/skip-turn-debt` (protocolo 9)**

## Correção nesta branch

- Pular a vez de quem deve não perdoa nem adia a dívida:
  - Se o caixa já cobrir a dívida, paga automaticamente e passa a vez.
  - Se caixa + venda líquida ao banco (`bank_proceeds`, descontando sócios e ignorando ruas presas/garantias/em disputa) não cobrirem a dívida, decreta falência na hora.
  - Se cobrirem, emite `GameEvent::DebtForced` e abre uma janela obrigatória de 60 s (`FORCED_DEBT_MS`) com `ForcedDebtDialog` (sem Esc/X): vender propriedades ao banco e pagar, ou declarar falência direta; se o tempo acabar, fale automaticamente.
- `PROTOCOL_VERSION` subiu para `9` por causa do novo evento `debt_forced`.

## Arquivos principais alterados

- `crates/gameplay/src/game/removal.rs`, `dues.rs`, `sales.rs`, `mod.rs`, `turn.rs`, `negotiation.rs`
- `crates/gameplay/src/event.rs`, `crates/gameplay/src/view.rs`
- `crates/protocol/src/lib.rs`, `crates/server/src/room/play.rs`
- `client/scripts/dialogs/forced_debt_dialog.gd`, `modal.gd`, `kit/overlay.gd`, `kit/frame.gd`, `match/match_data.gd`, `screens/match_screen.gd`, `hud/desk.gd`, `hud/director.gd`, `text/event_text.gd`

## Próximos passos

1. Testar em partida real com amigos o fluxo de pular vez com dívida e a contagem de 60 s.
2. Quando for publicar uma versão, atualizar `Cargo.toml` e `client/scripts/text/changelog.gd`.