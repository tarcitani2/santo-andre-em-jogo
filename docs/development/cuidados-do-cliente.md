# Cuidados ao mexer no cliente

Leia antes de criar tela, janela, animação ou imagem. O mapa das pastas está em `memory/modules/interface.md`.

- Tudo o que muda na tela do PC tem par no celular (`web/`). Antes de concluir, siga “Interface nova ou alterada” em `docs/design/interface-celular.md`.
- Janela, tela, reação ou situação nova entra nas listas de `dev/`: ganha botão e passa a ser testada no `check` (`docs/development/modo-desenvolvedor.md`).
- O papel mostra sempre o último estado. Câmera, som e rosto podem atrasar; `Director` descarta o que ficou velho.
- Papel e ação são escolhidos em separado (`_choose_paper`, `_choose_actions`). Proposta recebida nunca toma o botão principal.
- O tampo do tabuleiro só é repintado quando algo muda nele.
- Desenho não segura a textura: `load` dentro de `_draw` sem guardar vira quadro branco. Peça imagens a `Cast`.
- Arte nova em `client/art/`: importe e rode `docs/design/pranchas-novas/importar.py` (WebP e `mipmaps`) e `python tools/measure_heads.py`, que centraliza os rostos.
- Imagem grande só por `Cast`: ele carrega em segundo plano e solta as mais antigas acima de 256 MB. Quem desenha uma vez só guarda a textura.
- Valor digitado é `MoneyField`, em centavos inteiros e com `limit` para o próprio saldo.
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
