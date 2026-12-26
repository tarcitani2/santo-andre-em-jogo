# Contratos
> Oferta pública, contraproposta, janela de 20 s e decisão final do dono

- Arquivos: `crates/contracts/`, `crates/gameplay/src/game/negotiation.rs`
- Testes: `crates/contracts/src/negotiation.rs`, `crates/gameplay/tests/rules/scenarios.rs`
- GDD: Negociação

## Como funciona

`Negotiation` guarda dono, ruas em disputa (fixas), oferta inicial e rivais. Etapas: `Open` (um lado responde) → `Window` (prazo) → `Deciding` (só se houve rival). Sem rival, a oferta aceita fecha sozinha no prazo. Cada cobertura chama `extend_window`: sobram ao menos 15 s, até 2 min a mais no total.

O crate `contracts` decide quem concordou com o quê. `gameplay` confere títulos e dinheiro e executa.

## Invariantes

- Vale o relógio do servidor: no instante do prazo a intervenção já é recusada.
- Mudança de termos cria versão nova. Aceite de versão antiga é recusado.
- Cada rival tem uma oferta por disputa, que pode ser substituída. A oferta aceita não muda.
- Uma janela por vez na mesa. Dados ficam bloqueados enquanto ela está aberta.
- Títulos só mudam depois que o `Ledger` aceitou o dinheiro.
- Oferta que perde as condições sai sozinha (`OfferExpired`); as outras continuam. A disputa só cai quando não resta oferta. Rival nunca fecha sem escolha do dono.
- Quem propõe nunca descobre que o dono não tem troco: só quem envia o comando recebe erro sobre o próprio saldo.

## Falta

Oferta de venda iniciada pelo dono, permuta com vários donos, parcelas, garantias, imunidade, participação na renda. A janela só cobre transferência de ruas.
