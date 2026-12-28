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

- `check_invariants` roda a cada passo de 360 partidas aleatórias: dinheiro conservado, título só com dono ativo, uma janela por vez.
- Mesma semente, mesma partida.
- Falência só com dívida que o caixa não cobre. O banco compra tudo por metade da cotação e `share_estate` paga cada credor na proporção.
- Patrimônio alheio só aparece no evento `MatchFinished`.
- No fim do prazo só vale negócio cuja janela já fechou.
- Obra só em `visiting`: a rua própria onde a pessoa da vez parou neste turno. `has_built` limita a uma por turno.
- `set_owner` apaga as licenças dos dois lados. Não troque dono por outro caminho.
- Toda proposta passa por `count_proposal` e toda promessa por `promise`. Comando novo que venda ou empenhe algo chama `check_not_tied`.
- `exchange` nunca falha por falta de caixa: devolve a dívida, e `settle` cobra.
- O trem usa o sorteio da partida só quando `Content::train_runs`; as sementes antigas não mudam.
- `skip_turn` nunca perdoa nem adia dívida: paga se o caixa cobrir, fale na hora se nem vendendo ao banco (`bank_proceeds`) der, ou abre 60 s obrigatórios (`debt_deadline`) para vender e pagar ou falir.
- Feriado entra por `Content::in_season`: as cartas novas vão no fim, e as de sempre mantêm o número.
- O piloto anda, paga e passa. Não compra nem negocia.

- Dívida vem antes do descarte: quem está na vez pode ter uma carta a mais enquanto não paga.

## Provisório

Dois dados, sem regra de duplas. Desempate: mais ruas, depois quem joga por último.

## Medido

`.\dev.cmd simulate 1000 4 1000 0 0 500`: partidas, jogadores, turnos, meta em milhões, bairros, reserva em mil. Os robôs (`simulation/bots.rs`) usam todas as regras; sem reserva são impulsivos e se endividam. Mediana de 1000 partidas, só falência, com o caixa antigo de R$ 2,5 mi:

| Mesa | Primeira falência | Fim |
|---|---|---|
| 4 impulsivos | turno 85 (era 59) | 117 (era 72) |
| 4 com R$ 500 mil de reserva | 208 | 358 |
| 6 com reserva | 220 | 453 |
| 4 com reserva, meta de R$ 10 mi | 169 | 237 |

Com R$ 1 mi e a regra nova de obra (300 partidas, reserva de R$ 500 mil, antes da falência proporcional): primeira falência no turno 406, 391 e 388 com 4, 6 e 8 pessoas; obras por partida, 6,8 a 9,4.

São robôs, não pessoas: servem para comparar regras, não para prever a duração real. Com 6 lugares, os dois primeiros vencem um pouco mais (19% e 20% contra 14% a 16%).
