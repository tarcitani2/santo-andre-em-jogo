# Estado atual

**24/12/2026 · v0.2.0 · Fase 0 concluída nesta máquina; 1 e 2 parciais; 8 a 10 iniciadas**

Repositório público: https://github.com/tarcitani2/santo-andre-em-jogo

**Funciona:** sala com senha e metas de vitória, tabuleiro provisório de 12 casas, compra, aluguel, disputa pública de 10 s, falência, queda e volta, piloto do ausente, fim por prazo, patrimônio, bairros ou falência, classificação final. Cidade 3D com trânsito e dia/noite, seis personagens com reações, sons e ajustes locais.

**Última tarefa:** identidade visual “cartaz de oferta” e condições de vitória.

**Em andamento:** nada.

**Próxima:** item 1 de `memory/NEXT_TASKS.md` (dois PCs, precisa da pessoa). Sem a pessoa, comece pelo item 3.

## Testes reais

Tudo **na mesma máquina**, com processos separados: `check` com 71 testes Rust, Clippy, GDScript e partida com 3 clientes; partida no jogo exportado.

**Não testado:** dois PCs, rede virtual, firewall de outro PC, vídeo integrado, GitHub Actions, sons ouvidos por uma pessoa.

## Decisões que travam

Ordem dos credores e avaliação de garantias (fase 6); bairros e ruas com fontes (fase 3). Ver `memory/DECISIONS.md`.
