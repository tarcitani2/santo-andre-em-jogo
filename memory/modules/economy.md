# Economia
> Dinheiro em centavos, livro-caixa atômico, cotação e aluguel

- Arquivos: `crates/domain/src/money.rs`, `crates/economy/`, `data/economy/`
- Testes: `crates/economy/src/ledger.rs`, `crates/economy/src/valuation.rs`
- GDD: Economia

## Invariantes

- `Money` vai de 0 a R$ 1 trilhão. Negativo não existe, nem vindo da rede. Dívida é obrigação explícita.
- Percentual é `BasisPoints` (1 = 0,01%). Ajustes somam sobre a base e arredondam uma vez, meio centavo para cima.
- `Ledger::apply` executa todas as transferências ou nenhuma. Soma dos saldos + posição do banco = 0, sempre.
- Cotação, preço de venda e aluguel são valores distintos. Vender barato não muda a cotação.

## Provisório

`data/economy/prototype.json`: caixa inicial R$ 2,5 mi (hipótese do GDD), salário R$ 200 mil, aluguel de 30% da cotação e janela de 10 s (decidida no GDD). A cotação ainda é igual ao preço de referência: obras, vizinhança e eventos entram pelo parâmetro `adjustments` de `quote`.

## Falta

Crédito bancário, empréstimos privados, juros, garantias, venda de dívida. Fechar antes a ordem dos credores (ver `memory/DECISIONS.md`).
