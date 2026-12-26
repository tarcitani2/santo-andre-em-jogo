# Estado atual

**26/12/2026 · Santo André em Jogo · v0.5.1, pronta e ainda não publicada**

A 0.5.0 está no ar. Nela, o rosto do Zé do Pastel some quando ele comemora; a 0.5.1 corrige. **Protocolo 7:** quem está na 0.5.0 não entra, mas o jogo oferece a atualização.

## O que a 0.5.1 traz

- **Trem de Natal (D42):** regra em `game/train.rs`, cena em `client/scripts/train/`, música em `tools/music/trem.py`.
- **Quem oferece honra e limites de proposta (D43):** `game/talks.rs`.
- **Expulsar, seguir sem esperar e sair de vez (D44).**
- Licença acaba na troca de dono; pular a vez por maioria; preços menores (D36). Vender ao banco e adiantar parcelas (D38). Sorteio de quem começa (D37). Ferramentas dos lados (D39). Aba da dívida.
- Quatro trilhas novas (D41), feitas por outra ferramenta a pedido da pessoa; falta alguém ouvir em partida.

## Conferido em 26/12

Testes, clippy, passeios (inclusive `trem`) e `e2e -Train`: quatro jogos na mesma máquina viram o trem juntos. A cena roda a mais de 200 quadros por segundo numa RX 5700 XT; vídeo integrado não foi medido.

## Fora do git

Trailer em `docs/trailer/` (não publicado). Cópia em `.claude/worktrees/agent-abc8e555efead8f3e`: só apagar com a pessoa.

## Próximos passos

1. Publicar a 0.5.1, quando a pessoa pedir: será a primeira atualização de verdade pelo jogo.
2. Na release, subir também `atualizacao.json` e o `.pedacos`, senão ninguém recebe o aviso.
3. Visto em campo: 8 pessoas numa partida da 0.5.0, rodada 34, em 26/12. Falta: SmartScreen, vídeo integrado e a atualização vinda do GitHub.
