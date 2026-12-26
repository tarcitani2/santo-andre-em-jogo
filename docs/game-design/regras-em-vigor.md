# Regras em vigor

O que o servidor aplica hoje. O [GDD](gdd.md) manda; o número entre parênteses é a decisão correspondente. **P** marca valor ou regra provisória, escolhida para o jogo funcionar inteiro e à espera de mesas reais. Números ficam em `data/`, nunca no código.

## Tabuleiro (03, 04)

40 casas em volta retangular de 13 × 9, sentido horário a partir do canto superior esquerdo. Os quatro cantos são sempre casas especiais.

| Casa | Conteúdo |
|---|---|
| 0 | Início |
| 1–3, 5–7, 9–11 | Bairros 1, 2 e 3 |
| 4, 18, 24, 38 | Sorte ou Revés |
| 8, 14, 28, 34 | Companhias: Nova Limp, ferrovia, shopping, Ponto da Esfirra |
| 12 | Prisão, só visita |
| 13, 33 | Evento municipal |
| 15–17 | Bairro 4 |
| 19 | Restituição |
| 20 | Feriado |
| 21–23, 25–27, 29–31 | Bairros 5, 6 e 7 |
| 32 | Vá para a prisão |
| 35–37 | Bairro 8 |
| 39 | Imposto |

## Turno

1. **Parcelas.** No começo do turno vencem as parcelas dos empréstimos da pessoa, uma de cada vez.
2. **Dados.** Dois dados, uma rolagem, sem bônus de dupla (P). Passar pelo Início paga o salário uma vez por volta (35).
3. **Casa.** Resolve o destino. Casa livre pode ser comprada; recusou, continua com o banco, sem leilão (07).
4. **Gestão.** Antes de rolar e antes de encerrar, a pessoa pode construir, vender obra, pedir empréstimo e jogar cartas (P). Negociar pode a qualquer momento, por qualquer um.
5. **Encerrar.** Sem dívida pendente, passa a vez. Uma **rodada** termina quando a vez volta a quem está mais perto do primeiro assento.

## Valores (32)

- **Cotação** = referência × (100% + obra + vizinhança + eventos + inflação). Soma os percentuais e arredonda uma vez, meio centavo para cima. Todos os lotes são calculados a partir do mesmo estado.
- **Caixa inicial** (P): R$ 1 milhão (era 2,5).
- **Inflação** (P): +1% da referência por rodada.
- **Aluguel de rua** = cotação × taxa base × fator da obra × fator de eventos.
- **Tarifa de companhia** (P) = soma dos dados × valor por ponto da companhia × quantidade de companhias do mesmo dono.
- Os três valores são independentes: vender barato não muda a cotação.

## Obras (08–11)

| Tipo | Aluguel por nível | Cotação por nível | Vizinhos do bairro | Risco |
|---|---|---|---|---|
| Residencial | moderado | + | + | Quase não sente eventos |
| Comercial | alto | + | + | Sente apagão, enchente e greve |
| Industrial | alto | + | − | Sente crise industrial |
| Entretenimento | muito alto | ++ | + | Sente apagão, enchente e chuva |

- **Uma obra por turno, e só na rua onde a pessoa acabou de parar, se a rua já era dela.** A parada da compra não conta, nem continuar na casa de um turno para o outro. Pedido da pessoa em 25/12/2026.
- Três níveis por rua, custo por nível proporcional à referência (P). Companhia não recebe obra.
- O tipo é escolhido no primeiro nível e vale até demolir.
- **Autorização:** quem tem as três ruas do bairro constrói livremente. Quem não tem precisa da autorização de cada outro **dono** do bairro. Lote ainda no banco não impede (P).
- O pedido pode oferecer dinheiro e visitas grátis numa rua de quem pede. Uma assinatura vale por todas as ruas do vizinho no bairro. Pode ser feito a qualquer momento. Autorizar é permanente e irrevogável, vale para o lote, não para a pessoa: continua se quem autorizou vender e acompanha o lote se quem construiu vender (P).
- Vender obra ao banco devolve metade do custo do nível (P). Venda normal da rua leva a obra junto. Falência demole.

## Negociação (05, 21)

Oferta pública do comprador, contraproposta, aceite inicial, janela de 20 s e escolha final do dono. O GDD diz 10 s; a pessoa pediu mais tempo depois de jogar. **Cada lance deixa pelo menos 15 s para responder**, até 2 min além do prazo inicial (P): cobrir no último segundo não ganha mais nada. Acrescentam-se:

- **Anúncio de venda:** o dono publica “vendo por X”. O primeiro que aceitar abre a janela de 20 s e os outros podem cobrir.
- **O que pode trocar de mãos:** dinheiro (em uma direção), ruas, companhias, cartas da mão, créditos a receber, passe livre (N visitas sem pagar aluguel numa rua de quem dá) e participação na renda (percentual do aluguel de uma rua de quem dá, até a falência de uma das partes). Participação é a forma de sociedade do jogo.
- Rua com obra, participação ou passe leva tudo isso para o novo dono.
- A soma das participações de uma rua não passa de 90% (P).

## Aluguel devido (12)

Quem tem caixa paga na hora. Sem caixa, a dívida fica aberta e o credor pode **perdoar** tudo, **reduzir** o valor ou **aceitar parcelar**: o devedor propõe de 2 a 12 parcelas sem juros e o credor aprova (P). O devedor pode vender ruas, obras, tomar empréstimo ou receber resgate dos amigos.

## Crédito (13)

- **Banco:** empresta até 25% do patrimônio líquido, descontado o que já deve (P). A pessoa escolhe de 2 a 12 parcelas, uma por turno seu (P). Uma volta leva uns 6 turnos: com prazo menor, a conta chega antes do próximo salário.
- **Juros:** taxa básica da cidade, que muda com eventos, mais acréscimo por atraso no histórico da pessoa. Fixada na assinatura.
- **Entre jogadores:** qualquer um propõe emprestar ou pedir, com valor, número de parcelas, valor da parcela e garantia opcional (uma rua sem outra garantia). Só vale com aceite do outro.
- **Garantia:** se a parcela garantida não puder ser paga, o credor pode executar: fica com a rua e o empréstimo inteiro é quitado, sem troco (P). Rua em garantia não pode ser vendida nem usada em outra.
- Crédito a receber pode ser vendido em negociação; o devedor continua com as mesmas condições.
- Dívida total e parcelas só aparecem para credor e devedor (06). Propostas são públicas.

## Falência (14, 15)

Só com obrigação que o caixa não cobre. Antes, o credor pode executar garantia e os amigos podem resgatar. Ao falir, o banco fica com ruas e companhias, paga por elas metade da cotação (P) e soma o caixa que restou. Esse valor paga **todas** as dívidas na mesma proporção: a que venceu, as que esperavam a vez e o saldo dos empréstimos. Ninguém recebe mais do que tinha a receber; a sobra fica com o banco. Obras demolidas, cartas ao descarte, créditos em que era credor passam ao banco (P), participações e passes terminam.

## Prisão (18)

- Vai preso quem cai em “Vá para a prisão” ou tira a carta. Não passa pelo Início.
- Preso recebe aluguel, mas não anda, compra, vende nem constrói.
- A carta Denúncia anônima prende na hora. Se alguém defender em 10 s, a pessoa volta para onde estava.
- Sai com habeas corpus, fiança paga por **qualquer** jogador, ou dupla nos dados na sua vez. No terceiro turno preso, a fiança vira obrigação e a pessoa sai (P).

## Cartas (17)

- Sorte ou Revés: carta **imediata** resolve na hora, em público. Carta **estratégica** vai para a mão, secreta, limite de 3 (P); acima disso a pessoa escolhe uma para descartar.
- **Sabotagem** é jogada na própria vez contra uma rua ou pessoa e abre 10 s de reação. Qualquer jogador com carta de defesa pode anular. Sem defesa, o efeito vale.
- Aos outros só aparece quantas cartas cada um tem.

## Eventos municipais (16, 30)

Quem cai na casa sorteia. O efeito vale para todos por um número de rodadas e aplica-se uma única vez. Cada evento tem um clima visual, que não mexe em dinheiro. Dia e noite nunca alteram valores (29).

## Feriados

O computador do anfitrião diz a data ao abrir a sala. Em cada época do ano entram no baralho duas cartas imediatas e um evento municipal próprios: Ano Novo, Carnaval, Páscoa, Tiradentes, Trabalho, Corpus Christi, Independência, Padroeira, Finados, República, Consciência Negra, Natal, Festa Junina e aniversário da cidade. Datas, inclusive as que dependem da Páscoa, e efeitos em `data/cards/seasons.json` (P).

## Quem demora

Passados 3 min na mesma decisão, todos os outros conectados podem votar para pular a vez. Precisa ser unânime. A compra pendente volta ao banco; a dívida não some, cobra de novo na vez seguinte. Propostas não reiniciam o relógio.

## Entrar no meio

Quem chega com a partida andando pega uma vaga livre, começa do Início com o caixa inicial e joga depois dos que já estavam. Um lugar que já jogou não é reaproveitado.

## Ausência (37)

60 s de pausa por pessoa e partida, piloto conservador e, após 5 min fora, votação: a maioria dos conectados remove. Removido não é falido: ruas voltam ao banco com obras demolidas, caixa vai ao banco e dívidas dele são canceladas (P).

## Vitória (19)

A primeira condição escolhida na sala que se cumprir: prazo, patrimônio, bairros completos ou ser a última pessoa na mesa. Patrimônio = caixa + cotações + créditos a receber − dívidas. Empate: mais ruas; depois, quem joga por último (P).
