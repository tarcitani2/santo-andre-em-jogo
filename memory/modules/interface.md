# Cliente Godot
> Telas, HUD, tabuleiro 3D, personagens, ponte GDExtension e textos em português

- Arquivos: `client/`, `crates/godot-bridge/`, `tools/`
- Testes: `client/scripts/diagnostics/e2e_driver.gd`, `scripts/e2e.ps1`, `client/scripts/dev/dev_tour.gd`, `scripts/tour.ps1`, `crates/protocol/tests/translations.rs`
- Visual: `docs/design/direcao-visual.md`

## Como funciona

`main.gd` liga os sinais de `GameClient` (ponte Rust) às telas. O 3D existe só em `table/`: `TableView` desenha a mesa sob a partida inteira e recebe o retângulo que o tabuleiro deve ocupar. Menus e sala têm o fundo 2D `Backdrop`. `MatchData` lê o que o servidor mandou; `Orders` envia intenções. A ponte converte JSON preservando inteiros; por isso o JSON do Godot não é usado.

| Pasta em `client/scripts/` | Conteúdo |
|---|---|
| `kit/` | Peças das janelas novas: `Frame`, `Banner`, `Field`, `SolidKey`, `InfoRow`, `Overlay`. Tela nova usa isto |
| `casting/` | Escolha do personagem: `CastStage` (palco animado), `CastSheet`, `CastTile` |
| `menu/` | Peças do menu (`Places`, `PlaceShow`, `MenuPanel`, `PlaceTag`) e os formulários `HostForm` e `JoinForm`, sobre `RoomForm` |
| `screens/` | Menu, escolha do personagem, sala, partida, resultado |
| `table/` | `Table` (câmera e peões), `BoardFace` (casas, pintadas em 2D e coladas no tampo), `Pawn`, `Centerpiece`, `MeshKit` |
| `hud/` | Peças da partida, uma por lugar da tela (tabela em `docs/design/direcao-visual.md`); `Desk` (papel e ação), `Director` (evento vira cena), `Impact` (cut-in em tela cheia com corte diagonal e raio), `CardReveal` (cutscene pública de cartas/eventos), `MoreKey` (botão compacto no canto), `News` (chat translúcido no canto inferior esquerdo), `Dossier` (a folha da direita), `DebtLine`, `Bid` |
| `dialogs/` | `Modal` (moldura das janelas da partida) e uma janela por arquivo: `TradeDialog`, `InboxDialog`, `HandDialog`, `BankDialog`, `WorksDialog`, `PersonDialog`; as pequenas em `Dialogs`; `SettingsDialog`, `CreditsDialog` |
| `actor/` | `Acting` (ocasião vira sentimento, imagem e movimento), `Lines` |
| `look/` | `Cast` (nome, cor, ritmo e imagens), `Cutout` (encaixe), retratos, `Model`, fundo, `Grain` (papel), paleta, preferências |
| `dev/` | Modo desenvolvedor: `DevMode` (ações), `DevPanel` (janela), `DevSituations` (mesas prontas), `DevSteps`, `DevTour` |
| `audio/` | `Music` (trilha), `Sounds` (efeitos do projeto) e `MenuSounds` (todo botão responde sozinho; o papel muda com `mark`) |
| `match/`, `net/`, `text/` | Dados e cartas, comandos, textos |

As imagens ficam em `client/art/`: `fichas/`, `fichas_hd/` (telas grandes) e `cast/` (reserva e `joy`). O índice do personagem em `Cast.PEOPLE` é o mesmo do protocolo (`CHARACTER_COUNT`).

## Cuidados

- Janela, tela, reação ou situação nova entra nas listas de `dev/`: ganha botão e passa a ser testada no `check` (`docs/development/modo-desenvolvedor.md`).
- O papel mostra sempre o último estado. Câmera, som e rosto podem atrasar; `Director` descarta o que ficou velho.
- Papel e ação são escolhidos em separado (`_choose_paper`, `_choose_actions`). Proposta recebida nunca toma o botão principal.
- O tampo do tabuleiro só é repintado quando algo muda nele.
- Desenho não segura a textura: `load` dentro de `_draw` sem guardar vira quadro branco. Peça imagens a `Cast`.
- Arte em `client/art/` precisa de `mipmaps/generate=true` no `.import`, senão serrilha pequena.
- Nome de função não pode se repetir como variável: aviso é erro.
- Propriedade mínima de um nó com script vai **depois** de `script` no `.tscn`, senão o `_init` a apaga.
- Lambda do GDScript guarda o valor da variável local no momento em que nasce.
- `client/sounds/local/` tem sons de menu de outro jogo que a pessoa trouxe. Fica fora do git e do jogo exportado: não são do projeto. O padrão são os sons próprios; neste computador, Ajustes → Som deixa escolher os dela.
- Música que se repete: o Godot só volta ao ponto exato se o arquivo acaba no fim de uma página Ogg. `tools/music/ogg.py` corta assim e `Music.turning` calcula a volta por compassos e andamento (`Music.SHAPES`, iguais aos de `tools/music/songs.py`).
- Ajuste novo: um valor em `Preferences.DEFAULTS`, com a variável de mesmo nome, e uma linha em `SettingsDialog`. O Godot não muda os Hz do monitor; o jogo oferece sincronia e limite de quadros.
- Troca de tela só por `main._show`, que passa pela `Curtain`. Nos roteiros automáticos e sem tela ela não roda, para não atrasar nem sair nas capturas.
- Foco: use `has_focus(true)`; sem isso o contorno aparece também para quem clicou.
- Dentro de um `clip_contents`, `Control` sem tamanho some quando o canto dele sai da área, mesmo que o desenho ainda apareça. Dê o tamanho real a quem desenha.
- Peça nova na partida ganha um lugar próprio na cena ou entra na `MomentBar`, que é uma fila. Nada desenhado por cima de outra peça.
- Classe com `_init` que herda de outra com `_init` precisa chamar `super()`.
- Mudou o Rust? Rode `.\dev.cmd build` antes do `e2e`, senão o jogo usa a ponte velha.
- Animação presa ao próprio nó, senão sobrevive à saída.
- Sair só por `main.quit_game`: o motor precisa de um ciclo para soltar os sons.
- Valor exato vem do servidor (obra, parcela, fiança). O cliente só formata com `GameClient.format_money`.
- Roteiro ponta a ponta: espere só estados que duram e `desk.is_quiet()` falso.
