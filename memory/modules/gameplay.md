# Partida
> Tabuleiro, turnos, dívida, falência, condições de vitória, visão privada, piloto e simulação

- Arquivos: `crates/gameplay/`, `crates/domain/src/dice.rs`, `data/board/`
- Testes: `crates/gameplay/tests/rules/`, `crates/gameplay/src/board.rs`
- GDD: Partida

## Como funciona

`Game::handle(ator, comando, agora)` executa sobre uma cópia e só troca o estado se der certo. Antes dele, chame `Game::advance(agora)`, que resolve janelas vencidas. `view_for` monta o que cada pessoa pode ver.

`Goals` reúne prazo, meta de patrimônio e bairros completos. Vence quem cumprir a primeira; ficar sozinho sempre vale. `settle_goals` roda depois de todo comando e o prazo, em `advance`. Patrimônio = caixa + cotações − dívida vencida.

Fases: `AwaitingRoll` → `AwaitingPurchase` ou `AwaitingPayment` → `AwaitingEndTurn` → próxima pessoa.

## Invariantes

- `check_invariants` roda a cada passo de 300 partidas aleatórias: dinheiro conservado, título só com dono ativo, uma janela por vez.
- Mesma semente, mesma partida.
- Falência só com dívida que o caixa não cobre. O caixa restante vai ao credor e as ruas voltam ao banco.
- Patrimônio alheio só aparece no evento `MatchFinished`.
- No fim do prazo só vale negócio cuja janela já fechou.
- O piloto anda, paga e passa. Não compra nem negocia.

## Provisório

Tabuleiro de 12 casas com nomes fictícios. Dois dados, sem regra de duplas. Desempate: mais ruas, depois quem joga por último.

## Medido

`.\dev.cmd simulate 500 4 1500 10 0` (partidas, jogadores, turnos, meta em milhões, bairros), com robôs descuidados e 4 jogadores:

| Fim | Resultado |
|---|---|
| Só falência | 6% terminam em 400 turnos |
| R$ 5 / 10 / 20 mi | 33 / 99 / 216 turnos em média |
| 1 bairro | 79 turnos; 2 bairros quase não acontece |

Meta baixa favorece quem começa: 312 contra 210 vitórias em mil com R$ 5 mi.
