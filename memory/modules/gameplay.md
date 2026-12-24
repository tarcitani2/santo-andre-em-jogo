# Partida
> Tabuleiro, turnos, dívida, falência, visão privada, piloto e simulação

- Arquivos: `crates/gameplay/`, `crates/domain/src/dice.rs`, `data/board/`
- Testes: `crates/gameplay/tests/rules/`, `crates/gameplay/src/board.rs`
- GDD: Partida

## Como funciona

`Game::handle(ator, comando, agora)` executa sobre uma cópia e só troca o estado se der certo. Antes dele, chame `Game::advance(agora)`, que resolve janelas vencidas. `view_for` monta o que cada pessoa pode ver.

Fases: `AwaitingRoll` → `AwaitingPurchase` ou `AwaitingPayment` → `AwaitingEndTurn` → próxima pessoa.

## Invariantes

- `check_invariants` roda a cada passo de 300 partidas aleatórias: dinheiro conservado, título só com dono ativo, uma janela por vez.
- Mesma semente, mesma partida.
- Falência só com dívida que o caixa não cobre. O caixa restante vai ao credor e as ruas voltam ao banco.
- O piloto anda, paga e passa. Não compra nem negocia.

## Provisório

Tabuleiro de 12 casas com nomes fictícios. Dois dados, sem regra de duplas. Vence quem sobra.

## Medido

`.\dev.cmd simulate 1000 4`: sem obras, poucas partidas terminam por falência em 400 turnos (cerca de 48% com 2 jogadores e 6% com 4). A vitória por prazo ou patrimônio será necessária cedo.
