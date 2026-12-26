# Modo desenvolvedor

Testa qualquer situação, animação, janela ou tela sem jogar até chegar nela. Usa as telas, o servidor e as regras de verdade.

```powershell
.\dev.cmd dev
```

Também abre com **F1** em `.\dev.cmd client`, menos dentro de uma sala de verdade.

**No jogo instalado:** nos créditos, cinco cliques seguidos em “Criação e direção” ou em “Programação” abrem o painel. Vale até fechar o jogo.

| Tecla | Faz |
|---|---|
| F1 | Mostra ou esconde o painel, que é uma janela separada |
| F2 | Repete a última ação |
| F3 | Congela e solta as animações |

## O painel

- **Jogar como**: troca quem você é. Dá para propor como Ana e aceitar como Bia. “Virar quem está na vez” troca sozinho; “Os outros jogam sozinhos” liga robôs descuidados.
- **Velocidade**: de 10% a 100%, parar e andar um quadro. Os relógios do servidor não mudam.
- **Situações**: mesas prontas (proposta, disputa, dívida, prisão, sabotagem, falência, vitória…). Cada clique começa do zero.
- **Animações**: reação de cada personagem, com a força da fala, dados e todas as cartas.
- **Telas**: cada janela da partida e cada tela do jogo; enfeites de cada festa fora da época. O baralho do modo dev já tem as cartas de todos os feriados.
- **Mesa**: dinheiro, dono e obra das ruas, cartas, próximo dado, casa onde cair, evento, prisão, relógio e vencedor.
- **Sons**: um botão para cada efeito.

## Passeio automático

`.\dev.cmd tour` abre tudo isso sozinho e acusa erro de script ou pedido recusado. Faz parte do `check`. Com `-Windowed` salva uma foto de cada parada em `target\tour`; `-Part situacoes`, `animacoes`, `janelas`, `telas`, `elenco`, `segredo`, `trem`, `epocas`, `uso` ou `painel` faz só um pedaço, `-Only "oito,imposto"` só as paradas com esses nomes, e `-Size 1920x1080` muda a janela.

## Acrescentar

| O quê | Onde |
|---|---|
| Situação | Uma linha em `client/scripts/dev/dev_situations.gd` |
| Reação | `OCCASIONS` em `client/scripts/dev/dev_mode.gd` |
| Janela ou tela | `DIALOGS` ou `SCREENS` em `client/scripts/dev/dev_panel.gd` |
| Mudança nova na mesa | `TableChange` em `crates/gameplay/src/game/dev.rs` e uma função em `client/scripts/dev/dev_steps.gd` |

O que entra nessas listas ganha botão e parada no passeio.

## Travas

O servidor só aceita o modo com duas coisas juntas: sala aberta com `dev` e endereço deste computador, que ninguém de fora alcança. Uma sala comum responde `dev_only`. Ao entrar numa sala de verdade, o painel fecha, as teclas param de responder e a velocidade volta ao normal. Toda mesa montada precisa ser possível numa partida: um teste sorteia milhares de mudanças e confere as regras depois de cada uma.
