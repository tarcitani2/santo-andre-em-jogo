# Índice

| Preciso de | Abrir |
|---|---|
| Estado e próxima ação | `memory/CURRENT.md` |
| Tarefas | `memory/NEXT_TASKS.md` |
| Fases, dependências e critérios | `memory/ROADMAP.md` |
| Decisões | `memory/DECISIONS.md` |
| Defeitos e limitações | `memory/KNOWN_ISSUES.md` |
| Regras: decisões e o que vale hoje | `docs/game-design/gdd.md`, `docs/game-design/regras-em-vigor.md` |
| Plano do evento de Ano Novo | `docs/game-design/virada.md` |
| Ruas, bairros e fontes | `docs/game-design/bairros-e-ruas.md` |
| Pesquisa da mesa | `docs/game-design/pesquisa-regras-de-mesa.md` |
| Camadas e versões | `docs/architecture/overview.md`, `docs/architecture/stack.md` |
| Telas, cores, câmera e falas | `docs/design/direcao-visual.md` |
| **Interface no celular e roteiro de toda interface nova** | `docs/design/interface-celular.md` |
| Modo desenvolvedor e passeio | `docs/development/modo-desenvolvedor.md` |
| Medir desempenho | `docs/performance/medicao.md` |
| Ajuda de rede ao jogador | `docs/networking/guia-do-anfitriao.md` |

## Módulos

Gerada por `.\dev.cmd docs -Update`.

<!-- modules:start -->
| Tema | Arquivos |
|---|---|
| `memory/modules/architecture.md`: Camadas, dependências entre crates, comandos e distribuição | `Cargo.toml`, `scripts/`, `installer/`, `crates/updater/` |
| `memory/modules/contracts.md`: Oferta pública, contraproposta, janela de 20 s e decisão final do dono | `crates/contracts/`, `crates/gameplay/src/game/negotiation.rs` |
| `memory/modules/economy.md`: Dinheiro em centavos, livro-caixa atômico, cotação e aluguel | `crates/domain/src/money.rs`, `crates/economy/`, `data/economy/` |
| `memory/modules/gameplay.md`: Tabuleiro, turnos, dívida, falência, condições de vitória, visão privada, piloto e simulação | `crates/gameplay/`, `crates/domain/src/dice.rs`, `data/board/` |
| `memory/modules/interface.md`: Telas, HUD, tabuleiro 3D, personagens, ponte GDExtension e textos em português | `client/`, `crates/godot-bridge/`, `tools/` |
| `memory/modules/multiplayer.md`: Protocolo, sala, conexão, reconexão, pausas e limites | `crates/protocol/`, `crates/server/`, `crates/net-client/` |
<!-- modules:end -->
