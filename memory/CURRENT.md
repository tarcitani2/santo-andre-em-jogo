# Estado atual

**26/12/2026 · Santo André em Jogo · v0.5.3 publicada**

A 0.5.3 está no ar desde 26/12, com as regras da 0.5.1. **Protocolo 7:** quem está na 0.5.0 não entra na sala, mas o jogo oferece a atualização ao abrir.

## O que a 0.5.1 traz

- **Trem de Natal (D42):** regra em `game/train.rs`, cena em `client/scripts/train/`, música em `tools/music/trem.py`.
- **Quem oferece honra e limites de proposta (D43):** `game/talks.rs`.
- **Expulsar, seguir sem esperar e sair de vez (D44).**
- Licença acaba na troca de dono; pular a vez por maioria; preços menores (D36). Vender ao banco e adiantar parcelas (D38). Sorteio de quem começa (D37). Ferramentas dos lados (D39). Aba da dívida.
- Quatro trilhas novas (D41), feitas por outra ferramenta a pedido da pessoa; falta alguém ouvir em partida.

## Conferido em 26/12

Testes, clippy, passeios (inclusive `trem`) e `e2e -Train`: quatro jogos na mesma máquina viram o trem juntos. A cena roda a mais de 200 quadros por segundo numa RX 5700 XT; vídeo integrado não foi medido.

Depois de publicar, uma cópia da 0.5.0 instalada foi montada como 0.5.1 pelo código do próprio jogo, baixando 7,6 MB do GitHub em 14 s, com todos os arquivos conferidos. A cópia também trocou os arquivos e reabriu sozinha. A 0.5.1 só procura versão nova ao abrir. A 0.5.2 procura também a cada 5 minutos na tela inicial, sem insistir numa versão já avisada (`Updater.check_again`).

**Novo na 0.5.3:** cinco cliques nos créditos abrem o modo desenvolvedor no jogo instalado (D45); botão "Atualizar o jogo" na tela inicial (`UpdateDialog.ask`, `Updater.ask`), que diz por que a procura falhou e abre a página do instalador. Motivo: no PC de um amigo o aviso não aparece e a causa ainda é desconhecida; falta saber que versão ele tem.

## Fora do git

Trailer em `docs/trailer/` (não publicado). Cópia em `.claude/worktrees/agent-abc8e555efead8f3e`: só apagar com a pessoa.

## Próximos passos

1. Ouvir de quem atualizar: se o aviso apareceu, se a troca funcionou e como foi o trem numa partida de verdade.
2. Em toda release, subir junto `atualizacao.json` e o `.pedacos`, senão ninguém recebe o aviso.
3. Falta conferir: duas redes, SmartScreen, vídeo integrado e expulsar com gente de verdade.
