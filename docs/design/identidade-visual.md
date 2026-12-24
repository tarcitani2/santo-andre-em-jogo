# Identidade visual

![Disputa por uma rua](disputa.jpg)

**Ideia:** cartaz de oferta. O jogo é sobre alguém gritar “Espera, eu pago mais!”. Tudo o que está à venda ou em disputa vira cartaz amarelo pintado a pincel, como os de supermercado e imobiliária de bairro. O resto fica quieto, em placa de rua, para o cartaz falar alto.

## Cores

| Nome | Valor | Uso |
|---|---|---|
| Cartaz | `#FFD60A` | Só o que está em oferta ou a jogada da pessoa |
| Pincel | `#D81E2C` | Letra de cartaz, urgência, “Espera, eu pago mais!” |
| Placa | `#12307A` | Nome de rua e título de janela, com filete branco |
| Placa funda | `#0C1F4F` | Painéis sobre a cidade |
| Esmalte | `#FFFFFF` | Texto sobre azul e linha da pessoa da vez |
| Asfalto | `#232A38` | Texto sobre amarelo e branco |

Nenhum casaco usa amarelo, vermelho ou azul de placa. Bairro aparece como borda do lote; dono, como placa com a inicial. Formas diferentes, para não depender só da cor.

## Letras

- **Cartaz**: fonte própria, só maiúsculas, para preço, grito e vitória. Nunca em texto corrido.
- **Bahnschrift**: letra de sinalização que já vem no Windows, para todo o resto. Reserva: Segoe UI.

## Cidade

Low poly com cores nos vértices. Referências reinventadas: vila ferroviária e torre do relógio (Paranapiacaba), centro cívico com mosaico (Rino Levi e Burle Marx), fábrica de telhado dente de serra, trólebus, ipês e serra com neblina. Dia, tarde e noite mudam só a luz.

## Voz

Provocação de amigo, curta e sem ofensa. A mesma piada aparece para todos. Botão diz o que acontece: “Comprar por R$ 1.000.000,00”.

## Regras de uso

1. Amarelo é raro. Se dois elementos amarelos não pedem ação, um está errado.
2. Valor abreviado no cartaz sempre traz o exato embaixo.
3. Movimento responde a um evento. **Menos movimento**, nos ajustes, desliga câmera, falas e passagem do dia.
4. Animação nunca atrasa nem muda resultado.

## Como refazer

`.\dev.cmd art` redesenha a fonte, o ícone e os sons a partir de `tools/`. Modelos nascem em `client/scripts/world/`. Tudo é do projeto, licença MIT, sem arquivo de terceiros.
