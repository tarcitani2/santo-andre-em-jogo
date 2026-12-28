# Cliente Godot
> Telas, HUD, tabuleiro 3D, personagens, ponte GDExtension e textos em português

- Arquivos: `client/`, `crates/godot-bridge/`, `tools/`
- Testes: `client/scripts/diagnostics/e2e_driver.gd`, `scripts/e2e.ps1`, `client/scripts/dev/dev_tour.gd`, `scripts/tour.ps1`, `crates/protocol/tests/translations.rs`
- Em `docs/design/`, veja `direcao-visual.md`, `elenco-conceitos.md` e `pranchas-novas/` (SZ Boys). Trailer em `docs/trailer/`.

## Como funciona

`main.gd` liga `GameClient` às telas. Só `table/` usa 3D. `TableView` recebe a área do tabuleiro e desenha a mesa sob a partida. Menus e sala usam `Backdrop` em 2D. `MatchData` lê os dados do servidor e `Orders` envia intenções. A ponte Rust converte o JSON para preservar inteiros.

| Pasta em `client/scripts/` | Conteúdo |
|---|---|
| `kit/` | Peças das janelas novas: `Frame`, `Banner`, `Field`, `SolidKey`, `InfoRow`, `Overlay`, `QrCode`. Tela nova usa isto |
| `casting/` | Escolha do personagem: `CastStage` (palco animado), `CastSheet`, `CastTile` |
| `menu/` | Peças do menu (`Places`, `PlaceShow`, `MenuPanel`, `PlaceTag`) e os formulários `HostForm` e `JoinForm`, sobre `RoomForm` |
| `screens/` | Menu, escolha do personagem, sala, partida, resultado |
| `table/` | `Table` (câmera e peões), `BoardFace` (casas, pintadas em 2D e coladas no tampo), `Pawn`, `Centerpiece`, `MeshKit`, `Season` (que feriado é e os desenhos dele em `art/season/`), `TableDecor` (vinheta e luzes de Natal, em 2D) e `SeasonPieces` (objetos do feriado, em duas camadas de desfoque). O menu usa os mesmos desenhos em `MenuDecor` e `SeasonSky`, e as teclas em `SeasonTrim`; quem se veste entra no grupo `Season.GROUP` e tem `dress()` |
| `hud/` | Peças da partida, uma por lugar da tela (tabela em `docs/design/direcao-visual.md`); `Desk` (papel e ação), `Drawer` (gaveta), `Director` (evento vira cena), `Impact` (cena), `CardReveal` (cartas), `News`, `Dossier` (a folha) |
| `dialogs/` | `Modal` (moldura das janelas da partida) e uma janela por arquivo: `TradeDialog`, `InboxDialog`, `HandDialog`, `BankDialog`, `WorksDialog`, `PersonDialog`, `MobileInviteDialog`; as pequenas em `Dialogs`; `SettingsDialog`, `CreditsDialog` |
| `actor/` | `Acting` (ocasião vira sentimento, imagem e movimento), `Lines`, `Banter` (tédio e provocações das fotinhos) |
| `look/` | `Cast` (nome, cor, ritmo e imagens), `Cutout` (encaixe), retratos, `Model`, fundo, `Grain` (papel), paleta, preferências |
| `secret/` | Código do menu e animação que liberam os SZ Boys. Falas em `actor/voices.gd` |
| `dev/` | Modo desenvolvedor: `DevMode` (ações), `DevPanel` (janela), `DevSituations` (mesas prontas), `DevSteps`, `DevTour` |
| `audio/` | `Music` (trilha), `Sounds` (efeitos do projeto) e `MenuSounds` (todo botão responde sozinho; o papel muda com `mark`) |
| `update/` | `Updater` (procura, baixa e confere), `Pieces` (corte dos arquivos), `UpdateDialog` |
| `match/`, `net/`, `text/` | Dados e cartas, comandos, textos |

Imagens em `client/art/`: `fichas/`, `fichas_hd/` e `cast/`. `Cast.REACTIONS`: 6 base + `bored`, `laugh`, `sweat`, `cheer`. Índice em `Cast.PEOPLE` = protocolo (`CHARACTER_COUNT`); de `Cast.SECRET_FROM` em diante são secretos.

## Cuidados

Antes de criar tela, janela, animação ou imagem, leia `docs/development/cuidados-do-cliente.md`. Os que mais pegam:

- Janela, tela, reação ou situação nova entra nas listas de `dev/`, para ganhar botão e teste.
- **Toda interface nova ou alterada vale para PC e celular.** Siga o roteiro de `docs/design/interface-celular.md`, que também diz onde fica cada peça.
- `web/`: cliente PWA (ES2022 puro, sem Node). `store.js` guarda o estado, `reactions.js` as caras, `ui/event_stage.js` (`MobileDirector`) os eventos em quatro níveis, `ui/kit.js` as peças, `ui/match_screen.js` a casca, que nasce uma vez e só é atualizada. `patch` só troca o que mudou: o que não se vê vai num `data-`.
- `Terms` é sempre do lado de quem fica com a rua: `gives` é do comprador, `receives` é do dono, mesmo quando o dono escreve.
- Mudou `messages.gd`, `cast.gd`, `cards.gd`, `season_text.gd` ou a letra Trilho? Rode `.\dev.cmd web-sync` (`check-web.ps1` cobra).
- Mudou o Rust? Rode `.\dev.cmd build` antes do `e2e`, senão o jogo usa a ponte velha.
- Imagem grande só por `Cast`; valor digitado só por `MoneyField`; troca de tela só por `main._show`.
- Valor exato vem do servidor. O cliente só formata.
