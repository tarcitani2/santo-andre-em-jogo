# Estado atual

**25/12/2026 · v0.3.0 publicada no GitHub**

**Feito por último:**
- Trilha original (menu, sala, partida, disputa) e 12 sons de menu próprios, em `tools/music/`; volume próprio em Ajustes. A pessoa ainda não ouviu.
- Versão 0.3.0: instalador em `dist/` (101 MB). Instalado, jogado e desinstalado. Guia do anfitrião atualizado.
- Balanceamento: robôs que usam todas as regras, empréstimo mais longo (D18) e sócio falido que não recebe mais parte do próprio pagamento.
- Estilo novo em tudo: folha da direita (`client/scripts/hud/dossier.gd`), sala de espera, fim de jogo e aviso de conexão caída. `Paper` e os botões antigos do tema foram apagados.
- Janelas da partida (`client/scripts/dialogs/`) e modo desenvolvedor (`docs/development/modo-desenvolvedor.md`), com 4 situações e 2 telas a mais.

**Artes das janelas:** esta memória citava referências de gibi (1 a 8) e uma folha de recortes. Em 25/12 não estavam em `client/art/`, `docs/design/` nem entre os downloads. As janelas foram feitas sem elas; se a pessoa mandar, é só encaixar.

**Cópia antiga:** o worktree `.claude/worktrees/agent-abc8e555efead8f3e` já foi aproveitado aqui. Só o aluguel menor ficou de fora, de propósito. Apagar só com a pessoa.

**Próxima ação:**
1. Ouvir a pessoa e o amigo dela sobre a 0.3.0, a trilha e o ritmo.
2. K10: arte dos personagens em alta.
3. Jogar uma mesa de verdade para conferir o ritmo; as medidas atuais são de robôs.

## Testes reais

25/12/2026 (mesma máquina), depois das telas novas, do balanceamento e da trilha: `.\dev.cmd check` passou inteiro (183 testes Rust, E2E com 3 clientes, passeio com 121 paradas). Fotos conferidas em 1280×720, 1024×768 e 1720×720.

**Jogo instalado (0.3.0):** partida com 3 janelas do executável instalado, reconexão incluída, sem erro; quadro mediano de 1,9 ms com RX 5700 XT. Sem sons de `client/sounds/local/` nem pranchas no pacote.

O instalador final também passou por cima da 0.2.0.

**Não testado:** aviso do firewall e do SmartScreen; painel com o jogo em tela cheia; 6 pessoas reais; 2 PCs; rede virtual; vídeo integrado; trilha e sons ouvidos por uma pessoa.
