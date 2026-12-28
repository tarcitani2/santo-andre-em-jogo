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

## Quem começa

Ao começar a partida, o servidor sorteia quem joga primeiro, com a mesma chance para todos, inclusive o anfitrião. Os outros seguem na ordem da mesa. Todos veem o sorteio na tela (`StarterDraw`).

## Turno

1. **Parcelas.** No começo do turno vencem as parcelas dos empréstimos da pessoa, uma de cada vez.
2. **Dados.** Dois dados, uma rolagem, sem bônus de dupla (P). Passar pelo Início paga o salário uma vez por volta (35).
3. **Casa.** Resolve o destino. Casa livre pode ser comprada; recusou, continua com o banco, sem leilão (07).
4. **Gestão.** Antes de rolar e antes de encerrar, a pessoa pode construir, vender obra, pedir empréstimo e jogar cartas (P). Negociar pode a qualquer momento, por qualquer um.
5. **Encerrar.** Sem dívida pendente, passa a vez. Uma **rodada** termina quando a vez volta a quem está mais perto do primeiro assento.

## Valores (32)

- **Cotação** = referência × (100% + obra + vizinhança + eventos + inflação). Soma os percentuais e arredonda uma vez, meio centavo para cima. Todos os lotes são calculados a partir do mesmo estado.
- **Caixa inicial** (P): R$ 1 milhão (era 2,5). Os preços caíram pela metade para acompanhar: ruas de R$ 75 mil a R$ 750 mil e companhias de R$ 250 mil a R$ 450 mil.
- **Inflação** (P): +1% da referência por rodada.
- **Aluguel de rua** = cotação × taxa base × fator da obra × fator de eventos.
- **Aluguel de rua** (P): 25% da cotação, sem obra.
- **Tarifa de companhia** (P): quem cai na companhia de outra pessoa **joga os dados de novo**, sem andar. Paga a soma × valor por ponto × quantidade de companhias do mesmo dono. O ponto vale 5% do preço: em média 35% dele por visita com uma só. Passe, passe livre e companhia fechada dispensam os dados. Quem deixa a vez ser pulada paga assim mesmo. Pedido da pessoa em 26/12/2026.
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
- O pedido pode oferecer dinheiro e visitas grátis numa rua de quem pede. Uma assinatura vale por todas as ruas do vizinho no bairro. Pode ser feito a qualquer momento. Quem autorizou não volta atrás, mas a licença **acaba quando qualquer uma das duas ruas muda de dono**, por venda, garantia ou falência. A obra que já existe fica; para o próximo nível é preciso pedir de novo. Pedido da pessoa em 25/12/2026.
- Vender obra ao banco devolve metade do custo do nível (P). Venda normal da rua leva a obra junto. Falência demole.

## Vender ao banco

Na própria vez, fora da prisão, a pessoa pode vender qualquer rua ou companhia ao banco. Ele paga **metade da cotação** (P) e metade do que custou cada nível de obra. É a mesma conta da falência (`bank_purchase`). A propriedade volta a ficar livre, sem obra, sócios nem passes; os sócios levam a parte deles do preço. Não vale para rua em garantia nem em disputa. Pedido da pessoa em 25/12/2026.

## Negociação (05, 21)

Oferta pública do comprador, contraproposta, aceite inicial, janela de 20 s e escolha final do dono. O GDD diz 10 s; a pessoa pediu mais tempo depois de jogar. **Cada lance deixa pelo menos 15 s para responder**, até 2 min além do prazo inicial (P): cobrir no último segundo não ganha mais nada. Acrescentam-se:

- **Anúncio de venda:** o dono publica “vendo por X”. O primeiro que aceitar abre a janela de 20 s e os outros podem cobrir.
- **O que pode trocar de mãos:** dinheiro (em uma direção), ruas, companhias, cartas da mão, créditos a receber, passe livre (N visitas sem pagar aluguel numa rua de quem dá) e participação na renda (percentual do aluguel de uma rua de quem dá, até a falência de uma das partes). Participação é a forma de sociedade do jogo.
- Rua com obra, participação ou passe leva tudo isso para o novo dono.
- A soma das participações de uma rua não passa de 90% (P).
- **Quem oferece honra.** Proposta, contraproposta e empréstimo ficam de pé por uma rodada inteira; só depois quem fez pode retirar. O outro lado recusa quando quiser. O que foi oferecido não pode ser vendido, dado em garantia nem jogado nesse tempo, a não ser para quitar uma dívida.
- **Faltou dinheiro na hora de fechar?** O negócio vale assim mesmo: vai o que há em caixa e o resto vira dívida com o outro lado.
- **Cobrir é pagar mais.** Um lance que outro da mesa já supera é recusado, e ninguém baixa o próprio. Dinheiro com rua ou carta junto é outra coisa: só o dono compara.
- **Limites por vez de jogar** (P, em `talks`): 5 propostas por pessoa, de qualquer tipo, inclusive pedido de parcelamento; 2 disputas; e 6 contrapropostas por negociação. Quem foi recusado só repete o mesmo pedido na própria vez seguinte.

Pedidos da pessoa em 26/12/2026: havia quem oferecesse muito e cancelasse, e quem mandasse propostas sem parar para o tempo acabar.

## Aluguel devido (12)

Quem tem caixa paga na hora. Sem caixa, a dívida fica aberta e o credor pode **perdoar** tudo, **reduzir** o valor ou **aceitar parcelar**: o devedor propõe de 2 a 12 parcelas sem juros e o credor aprova (P). O devedor pode vender ruas, obras, tomar empréstimo ou receber resgate dos amigos.

## Crédito (13)

- **Banco:** olha as propriedades e o **nome na praça**; veja a seção seguinte. A pessoa escolhe de 2 a 12 parcelas, uma por turno seu (P). Uma volta leva uns 6 turnos: com prazo menor, a conta chega antes do próximo salário.
- **Juros:** taxa básica da cidade, que muda com eventos, mais ou menos o ajuste da faixa do nome. Fixados na assinatura.
- **Adiantar:** na própria vez, antes dos dados ou de encerrar, dá para pagar uma ou mais parcelas antes do prazo, ou todas, do banco e de amigos. Sem desconto nos juros (P). Quitar solta a garantia.
- **Entre jogadores:** qualquer um propõe emprestar ou pedir, com valor, número de parcelas, valor da parcela e garantia opcional (uma rua sem outra garantia). Só vale com aceite do outro.
- **Garantia:** se a parcela garantida não puder ser paga, o credor pode executar: fica com a rua e o empréstimo inteiro é quitado, sem troco (P). Rua em garantia não pode ser vendida nem usada em outra.
- Crédito a receber pode ser vendido em negociação; o devedor continua com as mesmas condições.
- Dívida total e parcelas só aparecem para credor e devedor (06). Quem deve vê o total numa aba vermelha no próprio cartão, que abre a lista (`DebtsDialog`), inclusive as contas que esperam a vez. Propostas são públicas.

## Nome na praça (13)

Pedido da pessoa em 26/12/2026: no fim da partida dava para pegar um empréstimo atrás do outro. Cada pessoa tem uma nota de 0 a 100, privada, que começa em **50**. Números em `credit`, em `data/economy/rules.json` (P).

| O que acontece | Nota |
|---|---|
| Parcela do banco paga quando vence, em empréstimo de R$ 100 mil ou mais | +3 |
| Parcela que o caixa não cobriu, do banco **ou de amigo** | −15 |
| Perder a garantia, além do atraso | −25 |

Não melhoram a nota: empréstimo pequeno, parcela adiantada e empréstimo entre amigos. Senão dois amigos combinariam a nota.

| Faixa | Nota | Sobre as ruas | Sem ruas | Juros por parcela | Abertos | Espera |
|---|---|---|---|---|---|---|
| Sujo | 0–29 | 25% | nada | +3 pontos | 1 | 6 rodadas |
| Regular | 30–69 | 50% | R$ 50 mil | normais | 1 | 4 rodadas |
| Bom | 70–89 | 80% | R$ 100 mil | −0,5 ponto | 2 | 3 rodadas |
| Ótimo | 90–100 | 110% | R$ 150 mil | −1 ponto | 2 | 2 rodadas |

- **Quanto empresta** = “sobre as ruas” × o que o banco pagaria hoje por ruas e companhias que não são garantia + “sem ruas” − tudo o que a pessoa já deve, aos amigos também. Dinheiro no bolso não conta. Só o nome ótimo passa do valor das propriedades.
- **Espera** conta da rodada do último empréstimo do banco, mesmo que ele já tenha sido quitado.
- Quem tem o máximo de empréstimos do banco abertos precisa quitar um antes.
- Entre amigos nada muda: livre, e com o risco de não receber.
- A pessoa vê a nota, a conta e a tabela em Banco > Entenda (`CreditDialog`).

Simulação de 4 jogadores impulsivos, 1.000 partidas ou mais, antes e depois: empréstimos do banco por partida de 52 para 27, falências causadas por ele de 1,6 para 1,2, partida na metade dos casos de 311 para 386 turnos. Com jogadores prudentes: de 24 para 10 empréstimos e de 685 para 709 turnos. São robôs: falta uma mesa de verdade.

## Falência (14, 15)

Só com obrigação que o caixa não cobre. Antes, o credor pode executar garantia e os amigos podem resgatar. Ao falir, o banco fica com ruas e companhias, paga por elas o mesmo que pagaria numa venda (P) e soma o caixa que restou. Esse valor paga **todas** as dívidas na mesma proporção: a que venceu, as que esperavam a vez e o saldo dos empréstimos. Ninguém recebe mais do que tinha a receber; a sobra fica com o banco. Obras demolidas, cartas ao descarte, créditos em que era credor passam ao banco (P), participações e passes terminam.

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

## O Trem de Natal

De 1/12 a 6/1, uma vez por partida, o trem passa numa vez sorteada entre a 4ª e a 8ª rodada e deixa dois presentes por pessoa em casas sorteadas, fora as quatro dos cantos. **Passou por cima, pegou:** um por turno, e o dourado tem preferência. Três rodadas depois ele volta, leva o que sobrou e dá R$ 20 mil a quem não abriu nada. Números em `data/cards/gift_train.json` (P).

| Presente | O que faz | Chance |
|---|---|---|
| Envelope | R$ 60 mil ou R$ 120 mil | 48% |
| Obra de graça | Sobe um nível numa rua da pessoa, sem licença. Sem rua que sirva, R$ 90 mil | 14% |
| Vale-aluguel | O banco paga os 2 próximos aluguéis ou tarifas; o dono recebe igual | 14% |
| Carta surpresa | Vai para a mão. Com a mão cheia, R$ 60 mil | 12% |
| Carvão | Paga R$ 40 mil ao banco | 12% |
| Dourado (um só) | Uma rua livre, da metade mais barata. Sem nenhuma, R$ 250 mil | — |

O que há na caixa só é sorteado quando alguém abre. O relógio da partida para enquanto a mesa assiste.

## Quem demora

Passados 3 min na mesma decisão, os outros conectados podem votar para pular a vez. Vale a maioria deles; quem caiu não conta. A compra pendente volta ao banco. Se a pessoa estiver devendo, a vez **não** é pulada de graça: se o caixa cobrir, paga na hora e passa; se mesmo vendendo ao banco (descontada a parte dos sócios) não der, fale na hora; se der, abre uma janela obrigatória de 60 s para vender propriedades e pagar ou declarar falência (sem resposta, fale automaticamente). Propostas e pedidos de parcelamento não reiniciam o relógio, e o tempo de uma disputa não conta contra quem está na vez.

## Entrar no meio

Quem chega com a partida andando pega uma vaga livre, começa do Início com o caixa inicial e joga depois dos que já estavam. Um lugar que já jogou não é reaproveitado.

## Ausência (37)

- **Caiu:** 60 s de pausa por pessoa e partida. O anfitrião pode seguir sem esperar; a pessoa ainda pode voltar.
- **Saiu por conta própria**, pelo menu ou fechando o jogo: sai de vez e ninguém espera.
- **Expulsar:** o anfitrião tira qualquer um, na sala ou na partida. Aquele lugar não volta a abrir.

Depois da pausa, piloto conservador e, após 5 min fora, votação: a maioria dos conectados remove. Removido não é falido: ruas voltam ao banco com obras demolidas, caixa vai ao banco e dívidas dele são canceladas (P).

## Vitória (19)

A primeira condição escolhida na sala que se cumprir: prazo, patrimônio, bairros completos ou ser a última pessoa na mesa. Patrimônio = caixa + cotações + créditos a receber − dívidas. Empate: mais ruas; depois, quem joga por último (P).
