# Instruções para agentes

Jogo de negociação imobiliária em Santo André. Windows x64, 2 a 6 amigos, MIT. Godot 4.7 mostra, Rust decide.

## Começar

1. Leia `memory/CURRENT.md` e depois `memory/INDEX.md`.
2. Abra só o módulo da tarefa em `memory/modules/` e a seção do GDD que ele cita. Não leia o repositório inteiro.
3. Confira o código antes de confiar na memória. Se divergirem, o código vale e a memória deve ser corrigida.

O GDD (`docs/game-design/gdd.md`) manda nas regras. O que ele marca **Em aberto** não está decidido: use valor provisório em `data/`, registre em `memory/DECISIONS.md` e não apresente como regra.

## Limites da arquitetura

- O servidor decide tudo. O cliente envia intenções e nunca calcula resultado oficial.
- Regras não conhecem rede, Godot nem relógio: tempo e semente entram como parâmetro.
- Dinheiro é `Money`, em centavos inteiros. Nunca use ponto flutuante. Todo saldo muda pelo `Ledger`.
- Comando recusado não altera nada. `Game::handle` já garante isso.
- Saldo, mão e dívida total são privados. Nem uma recusa pode revelar o saldo de outra pessoa.
- Mudou uma mensagem de forma incompatível? Aumente `PROTOCOL_VERSION`.
- Dependências entre crates só as listadas em `scripts/check-architecture.ps1`.

## Padrões

- Código, comentários e logs em inglês. Interface, documentação e **commits** em português brasileiro.
- GDScript sempre tipado. Rust sem `unwrap`/`expect` fora de testes e sem `unsafe` fora da ponte.
- Erro novo do servidor precisa de texto em `client/scripts/text/messages.gd`; um teste cobra.
- **Interface vale para PC e celular.** Toda tela, janela, botão, texto, evento ou regra nova ou alterada é pensada para os dois na mesma tarefa: `client/` e `web/`. Se não couber num deles, registre o motivo em `memory/DECISIONS.md`. Roteiro em `docs/design/interface-celular.md`.
- Só crie módulo, abstração ou dependência com uso imediato.
- Personagem novo só entra com as rixas dele com cada um do elenco, ida e volta, em `client/scripts/actor/feuds.gd`; o passeio `rixas` cobra. Regras em `docs/design/direcao-visual.md`, em Rixas.
- Logs nunca levam senha, token, saldo ou endereço pessoal.
- Scripts `.ps1` só em ASCII (PowerShell 5.1).

## Comandos

`.\dev.cmd` lista todos. Os principais:

| Quando | Comando |
|---|---|
| Primeira vez | `.\dev.cmd setup` e `.\dev.cmd build` |
| Durante a tarefa | `.\dev.cmd test` |
| Ver uma tela, janela ou animação | `.\dev.cmd dev` ou `.\dev.cmd tour -Windowed` |
| Mexeu em cliente, ponte ou rede | `.\dev.cmd e2e` |
| Mexeu em `ponto/` | `scripts\ponto.ps1 -Prova` (precisa de Node) |
| Mexeu em `web/` | `scripts\check-web.ps1` e a tela em 390×844 e 844×390 |
| Antes de concluir | `.\dev.cmd check` |

`cargo` direto só funciona se houver Rust global; senão use `dev.cmd`.

## Concluir

Uma tarefa está pronta quando a regra tem teste, `check` passa e a memória foi atualizada:

1. **Substitua** o conteúdo de `memory/CURRENT.md`; não acumule histórico.
2. Atualize o módulo alterado e, se houver, `DECISIONS.md`, `KNOWN_ISSUES.md` e `NEXT_TASKS.md`, em `memory/`.
3. Rode `.\dev.cmd docs`.
4. Relate o resultado real, inclusive falhas. Teste na mesma máquina não vale como teste em duas redes.

Commit, push e publicação só quando a pessoa pedir.

## Publicar uma versão

**Obrigatório em toda atualização, sem exceção:** antes de montar, preencha a entrada da versão no topo de `client/scripts/text/changelog.gd`, com data, título, o que mudou e o recado dos desenvolvedores. É o que o jogo mostra em Novidades. O recado sai em nome da pessoa: mostre o texto a ela antes de publicar. Sem a entrada completa, `check` e `dist` param (`scripts/check-changelog.ps1`). O texto da release no GitHub conta as mesmas mudanças. Mudou `web/` ou `ponto/`? Publique também o ponto de encontro: `scripts\ponto.ps1`.
