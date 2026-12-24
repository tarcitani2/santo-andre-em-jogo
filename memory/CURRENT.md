# Estado atual

**24/12/2026 · rumo à v0.3.0 · nada disto foi enviado ao GitHub (lá está a v0.2.0)**

**Funciona no ramo `main` local:** tabuleiro de 40 casas com 24 ruas reais, oito bairros em 3D, personagem com nove escolhas e temperamento, HUD com o tabuleiro como moldura, negociação completa, obras, cartas, prisão, banco, protocolo 3 com descoberta de salas.

**Em andamento:** balanceamento do motor, parado no meio e **sem commit**, no worktree `.claude/worktrees/agent-abc8e555efead8f3e` (ramo `worktree-agent-abc8e555efead8f3e`): simulador novo, invariantes e `data/economy/rules.json`. Reveja com `git diff`, termine, junte em `main` e apague worktree e ramo.

**Próxima ação, nesta ordem:**

1. Terminar e juntar o balanceamento.
2. Rodar `.\dev.cmd check` inteiro: ainda não rodou depois da junção.
3. Revisar cliente e regras; conferir cada campo de `view.rs` e `event.rs` nas telas.
4. Versão 0.3.0 em `Cargo.toml` (só `client/project.godot` mudou), `dist`, instalador.
5. Atualizar `DECISIONS.md` (D11), `NEXT_TASKS.md`, `ROADMAP.md`, `KNOWN_ISSUES.md`.
6. Enviar para o GitHub.

## Testes reais

Na mesma máquina: 170 testes Rust passaram; partida `e2e -Windowed` com 3 clientes passou depois da junção. Quadro da partida, com dados simulados e RX 5700 XT: p50 0,8 ms.

**Não testado:** banco, cartas, obras e prisão jogados pela tela com servidor real; dois PCs; rede virtual; vídeo integrado; sons ouvidos por uma pessoa.
