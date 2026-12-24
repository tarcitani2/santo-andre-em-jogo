# Estado atual

**24/12/2026 · v0.1.0 · Fase 0 concluída nesta máquina; fases 1 e 2 parciais**

**Funciona:** abrir sala, entrar por endereço, senha, prontos, partida em tabuleiro 3D provisório de 12 casas, compra, aluguel, proposta pública, disputa de 10 s, falência, queda e volta, piloto do ausente, fim e retorno ao lobby. Instalador por usuário.

**Última tarefa:** fundação completa, revisão do núcleo com sete correções e contorno da queda do Godot na primeira importação.

**Em andamento:** identidade visual e polimento do cliente.

**Próxima:** item 1 de `memory/NEXT_TASKS.md` (dois PCs, precisa da pessoa). Sem a pessoa, comece pelo item 3.

## Testes reais

Tudo **na mesma máquina**, com processos separados:

- `check` do zero em pasta limpa: 63 testes Rust, Clippy, GDScript e partida com 3 clientes.
- Partida com 2 e 3 clientes no projeto, no jogo exportado e no instalado.
- Instalar, recusar com o jogo aberto e desinstalar.

**Não testado:** dois PCs, rede virtual, firewall de outro PC, vídeo integrado, GitHub Actions.

## Decisões que travam

Ordem dos credores e avaliação de garantias (fase 6); bairros e ruas com fontes (fase 3). Ver `memory/DECISIONS.md`.
