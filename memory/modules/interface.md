# Cliente Godot
> Telas, HUD, tabuleiro 3D, personagens, ponte GDExtension e textos em português

- Arquivos: `client/`, `crates/godot-bridge/`, `tools/`
- Testes: `client/scripts/diagnostics/e2e_driver.gd`, `scripts/e2e.ps1`, `client/scripts/dev/dev_tour.gd`, `scripts/tour.ps1`, `crates/protocol/tests/translations.rs`
- Em `docs/design/`, veja `direcao-visual.md`, `elenco-conceitos.md` e `pranchas-novas/` (SZ Boys). Trailer em `docs/trailer/`.

## Como funciona

`main.gd` liga `GameClient` às telas. Só `table/` usa 3D. `TableView` recebe a área do tabuleiro e desenha a mesa sob a partida. Menus e sala usam `Backdrop` em 2D. `MatchData` lê os dados do servidor e `Orders` envia intenções. A ponte Rust converte o JSON para preservar inteiros.

| Pasta em `client/scripts/` | Conteúdo |
|---|---|
| `kit/` | Peças das janelas novas: `Frame`, `Banner`, `Field`, `SolidKey`, `InfoRow`, `Overlay`. Tela nova usa isto |
| `casting/` | Escolha do personagem: `CastStage` (palco animado), `CastSheet`, `CastTile` |
| `menu/` | Peças do menu (`Places`, `PlaceShow`, `MenuPanel`, `PlaceTag`) e os formulários `HostForm` e `JoinForm`, sobre `RoomForm` |
| `screens/` | Menu, escolha do personagem, sala, partida, resultado |
| `table/` | `Table` (câmera e peões), `BoardFace` (casas, pintadas em 2D e coladas no tampo), `Pawn`, `Centerpiece`, `MeshKit`, `Season` (data) e `TableDecor` (vinheta e luzes da borda, em 2D) |
| `hud/` | Peças da partida, uma por lugar da tela (tabela em `docs/design/direcao-visual.md`); `Desk` (papel e ação), `Drawer` (gaveta), `Director` (evento vira cena), `Impact` (cena), `CardReveal` (cartas), `News`, `Dossier` (a folha) |
| `dialogs/` | `Modal` (moldura das janelas da partida) e uma janela por arquivo: `TradeDialog`, `InboxDialog`, `HandDialog`, `BankDialog`, `WorksDialog`, `PersonDialog`; as pequenas em `Dialogs`; `SettingsDialog`, `CreditsDialog` |
| `actor/` | `Acting` (ocasião vira sentimento, imagem e movimento), `Lines`, `Banter` (tédio e provocações das fotinhos) |
| `look/` | `Cast` (nome, cor, ritmo e imagens), `Cutout` (encaixe), retratos, `Model`, fundo, `Grain` (papel), paleta, preferências |
| `secret/` | Código do menu e animação que liberam os SZ Boys. Falas em `actor/voices.gd` |
| `dev/` | Modo desenvolvedor: `DevMode` (ações), `DevPanel` (janela), `DevSituations` (mesas prontas), `DevSteps`, `DevTour` |
| `audio/` | `Music` (trilha), `Sounds` (efeitos do projeto) e `MenuSounds` (todo botão responde sozinho; o papel muda com `mark`) |
| `match/`, `net/`, `text/` | Dados e cartas, comandos, textos |

Imagens em `client/art/`: `fichas/`, `fichas_hd/` e `cast/`. `Cast.REACTIONS`: 6 base + `bored`, `laugh`, `sweat`, `cheer`. Índice em `Cast.PEOPLE` = protocolo (`CHARACTER_COUNT`); de `Cast.SECRET_FROM` em diante são secretos.

## Cuidados

- Janela, tela, reação ou situação nova entra nas listas de `dev/`: ganha botão e passa a ser testada no `check` (`docs/development/modo-desenvolvedor.md`).
- O papel mostra sempre o último estado. Câmera, som e rosto podem atrasar; `Director` descarta o que ficou velho.
- Papel e ação são escolhidos em separado (`_choose_paper`, `_choose_actions`). Proposta recebida nunca toma o botão principal.
- O tampo do tabuleiro só é repintado quando algo muda nele.
- Desenho não segura a textura: `load` dentro de `_draw` sem guardar vira quadro branco. Peça imagens a `Cast`.
- Arte nova em `client/art/`: importe e rode `docs/design/pranchas-novas/importar.py` (BC7 e `mipmaps`), senão serrilha pequena e come memória.
- Propriedade mínima de um nó com script vai **depois** de `script` no `.tscn`, senão o `_init` a apaga.
- `client/sounds/local/` tem sons de menu de outro jogo que a pessoa trouxe. Fica fora do git e do jogo exportado: não são do projeto. O padrão são os sons próprios; neste computador, Ajustes → Som deixa escolher os dela.
- Música que se repete: o Godot só volta ao ponto exato se o arquivo acaba no fim de uma página Ogg. `tools/music/ogg.py` corta assim e `Music.turning` calcula a volta por compassos e andamento (`Music.SHAPES`, iguais aos de `tools/music/songs.py`).
- Ajuste novo: um valor em `Preferences.DEFAULTS`, com a variável de mesmo nome, e uma linha em `SettingsDialog`. O Godot não muda os Hz do monitor; o jogo oferece sincronia e limite de quadros.
- Troca de tela só por `main._show`, que passa pela `Curtain`. Nos roteiros automáticos e sem tela ela não roda, para não atrasar nem sair nas capturas.
- Foco: use `has_focus(true)`; sem isso o contorno aparece também para quem clicou.
- Dentro de um `clip_contents`, `Control` sem tamanho some quando o canto dele sai da área, mesmo que o desenho ainda apareça. Dê o tamanho real a quem desenha.
- Peça nova na partida ganha um lugar próprio na cena ou entra na `MomentBar`, que é uma fila. Nada desenhado por cima de outra peça.
- Mudou o Rust? Rode `.\dev.cmd build` antes do `e2e`, senão o jogo usa a ponte velha.
- `MatchData` é o mesmo objeto entre um estado e outro. Para comparar com o anterior, guarde uma cópia do que interessa, como `Director._hand`.
- Animação presa ao próprio nó, senão sobrevive à saída.
- Sair só por `main.quit_game`: o motor precisa de um ciclo para soltar os sons.
- Valor exato vem do servidor (obra, parcela, fiança). O cliente só formata com `GameClient.format_money`.
- Roteiro ponta a ponta: espere só estados que duram e `desk.is_quiet()` falso.
