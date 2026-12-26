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

Tudo em `data/economy/rules.json`: caixa inicial R$ 1 mi (pedido de quem jogou), salário R$ 200 mil, aluguel de 25% da cotação, crédito de até 25% do patrimônio em 2 a 12 parcelas. O cliente lê o prazo máximo de `my_credit.max_installments`. O que mudou e por quê: D18 e D36.
