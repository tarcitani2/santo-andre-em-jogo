# Banco Imobiliário | Regras de mesa e fluxos de decisão

**Caderno de pesquisa e game design · v0.1 · 24 de dezembro de 2026**

**Pergunta de projeto** — Quando vale a pena vender a um amigo justamente o terreno que falta para ele completar um bairro?

A edição estudada já permite fazer propostas a qualquer momento. O ponto de tensão é o custo de vender. Se houver um prédio, o dono precisa desmontá-lo antes de fechar a venda. Ele perde parte do investimento e corre o risco de o comprador desistir. A segunda parte deste caderno explora o que muda se o prédio puder acompanhar o terreno.

## Como ler

- **Parte I · Mesa** — análise do [manual da Estrela, Banco Imobiliário App, de 2016](https://estrela.vteximg.com.br/arquivos/Manual-Banco-Imobiliario-App.pdf), no modo normal **com notas, sem celular**. Esta é a referência escolhida para o tabuleiro físico. Outras caixas podem ter valores e procedimentos diferentes.
- **Parte II · Oficina** — proposta independente de jogo de negociação para amigos. Todas as decisões desta parte são provisórias.
- **[Leitura]** indica uma consequência inferida. **[Aberto]** indica que falta uma instrução precisa no manual consultado. Os exemplos usam valores hipotéticos quando indicado.
- Os diagramas usam Mermaid. As tabelas e os parágrafos também descrevem os caminhos para quem abrir o arquivo em um editor de texto simples.

**Índice** · [Preparação](#1-preparação) · [Turno](#2-turno) · [Destinos](#3-destinos) · [Cartas e detenção](#4-cartas-e-detenção) · [Mercado](#5-mercado) · [Obras](#6-obras) · [Dívidas](#7-dívidas) · [Fim](#8-fim-da-partida) · [Lacunas](#9-lacunas) · [Projeto digital](#10-projeto-digital) · [Rust](#13-arquitetura) · [Testes](#14-testes)

---

# Parte I · A mesa

## 1. Preparação

O objetivo padrão é sobreviver à falência dos demais. Liderar em dinheiro durante a partida não garante a vitória. Um participante com saldo zero continua jogando enquanto puder cumprir suas obrigações.

| Elemento | Organização inicial |
|---|---|
| Participantes | De 2 a 6, a partir de 8 anos. Cada um coloca seu peão no Início. |
| Banco | Um participante administra dinheiro, títulos e peças. Se também disputar a partida, mantém seu caixa separado e não recebe comissão. |
| Patrimônio | Organizar os 28 títulos por cor. São 22 terrenos e 6 companhias. O banco começa com os títulos disponíveis e as 80 peças de construção. |
| Eventos | Embaralhar as 32 cartas de Sorte ou Revés e formar uma pilha. |
| Caixa | A caixa traz 380 notas. Distribuir a quantia abaixo a cada pessoa e deixar o restante no banco. Os cartões da edição ficam de fora. |
| Ordem | Disputar a maior soma em dois dados. Quem vence lança de novo para andar. Depois joga a pessoa à esquerda. **[Aberto]** O desempate inicial não é detalhado. |

| Nota | Quantidade por pessoa | Subtotal |
|---:|---:|---:|
| $ 1.000 | 8 | $ 8.000 |
| $ 5.000 | 10 | $ 50.000 |
| $ 10.000 | 10 | $ 100.000 |
| $ 50.000 | 8 | $ 400.000 |
| $ 100.000 | 6 | $ 600.000 |
| $ 200.000 | 2 | $ 400.000 |
| $ 500.000 | 2 | $ 1.000.000 |
| **Total** | **46** | **$ 2.558.000** |

**Vocabulário.** Uma casa do percurso é uma posição do peão. Uma casa construída é uma melhoria no terreno. O título documenta a propriedade. Uma hipoteca mantém o vínculo com o dono e suspende a renda. Neste caderno, um turno inclui as jogadas extras da mesma pessoa, e uma rodada dá uma vez a cada participante ativo.

## 2. Turno

A negociação entre pessoas pode acontecer fora da vez do comprador. Construir e recuperar um título hipotecado dependem da própria vez. A sequência abaixo mostra o deslocamento e as obrigações que ele gera. Negociações aparecem separadamente na seção 5.

~~~mermaid
flowchart TD
    A[Começar a vez] --> B{Está detido?}
    B -->|Sim| C[Consultar seção 4]
    C -->|Permanece preso| Z[Passar a vez]
    C -->|Saiu| D[Ver lacuna sobre movimento]
    B -->|Não| E[Lançar os dois dados]
    E --> F{Terceira dupla seguida?}
    F -->|Sim| G[Ir à detenção]
    G --> Z
    F -->|Não| H[Andar a soma e conferir Início]
    H --> I[Resolver o destino e saldar dívidas]
    I --> J{Resultado}
    J -->|Falência| K[Verificar vitória na seção 8]
    J -->|Detenção| Z
    J -->|Livre e dupla| E
    J -->|Livre sem dupla| Z
~~~

1. Uma dupla ocorre quando os dois dados mostram a mesma face. Nas duas primeiras duplas, resolver o destino antes do novo lançamento. A terceira consecutiva leva à detenção. **[Leitura]** Tratar a terceira como envio direto, sem resolver um terceiro destino comum.
2. Verificar o Início durante o trajeto. Passar ou parar ali rende **$ 200.000**. Parar exatamente ali gera um pagamento. A colocação inicial dos peões não é uma volta.
3. Quem deixa de receber até o fim da jogada perde a oportunidade de cobrar depois. Essa regra expressa é sobre o Início. Não há prazo equivalente explícito para aluguel.
4. Se surgir uma cobrança, seguir a seção 7 antes de retomar a jogada. **[Leitura]** Uma prisão ou eliminação interrompe a sequência de duplas. A contagem não passa ao próximo jogador.

## 3. Destinos

| Onde o peão parou | O que acontece | Se o jogador não agir |
|---|---|---|
| Início | Conferir o pagamento da passagem | Perde o recebimento após a jogada |
| Feriado | Descanso sem operação financeira | A jogada segue normalmente |
| Receita Federal | Cumprir o débito impresso no tabuleiro | Se faltar caixa, seção 7 |
| Restituição de Imposto de Renda | Banco entrega o valor indicado | O manual não estabelece perda por esquecimento |
| Sorte ou Revés | Comprar a carta do topo e resolver a instrução | A compra é obrigatória |
| Cadeia por movimento comum | Apenas visita | Não fica preso |
| Ordem de ir à cadeia | Transporte direto, sem prêmio pelo trajeto | Não há escolha de permanecer |
| Terreno ou companhia | Verificar dono, hipoteca e tipo | Só a aquisição de um título livre é opcional |

~~~mermaid
flowchart TD
    A[Parou em um título] --> B{Há proprietário?}
    B -->|Não| C{Quer e pode pagar?}
    C -->|Sim| D[Pagar ao banco e receber o título]
    C -->|Não| E[Título continua disponível]
    B -->|Sim| F{É seu ou está hipotecado?}
    F -->|Sim| G[Sem cobrança]
    F -->|Não| H{Qual o tipo?}
    H -->|Terreno| I[Consultar aluguel pelo nível da obra]
    H -->|Companhia| J[Calcular taxa pelos dados]
    I --> K[Pagar ao dono conforme seção 7]
    J --> K
~~~

**Compra direta.** O preço vem do tabuleiro. O banco entrega o título após receber. **[Leitura]** Recusar deixa o bem livre. A edição não manda iniciar leilão a cada recusa. Não há compra forçada por um visitante quando o título já tem dono.

**Terreno de terceiro.** O título informa o aluguel aplicável ao terreno vazio ou ao nível construído. O dono cobra e o visitante paga. Completar uma cor libera obras. Não aplicar um multiplicador genérico de aluguel por cor sem indicação no título.

**Companhia de terceiro.** Multiplicar a soma dos dados pela tarifa do título. Se o mesmo dono reunir as seis companhias, dobrar essa taxa. Exemplo hipotético com dados 3 e 5 e tarifa de $ 7.000 por ponto — a conta dá $ 56.000 ou $ 112.000 com as seis. Uma companhia hipotecada não cobra de quem parar nela.

**Caso de mesa.** Bia cruza o Início com $ 30.000 e chega a um terreno com aluguel hipotético de $ 210.000. Recebendo o prêmio no trajeto, consegue pagar e termina com $ 20.000. Se ela tinha tirado uma dupla e segue livre, lança novamente.

## 4. Cartas e detenção

| Carta ou efeito | Resolução | Destino da carta |
|---|---|---|
| Ordem imediata | Cumprir o texto. Débitos seguem a seção 7. Se a instrução determinar outro destino, observar as condições da própria carta. | Fim da pilha após resolver |
| Ordem de prisão | Mover para a cadeia sem prêmio pela transferência | Fim da pilha |
| Habeas Corpus | Guardar, usar para sair sem fiança nem dupla ou vender a outra pessoa por preço combinado | Na venda muda de mão. Após o uso volta à pilha |
| Compra Livre | Pode ser guardada. O efeito específico depende do texto impresso. | Retorna após o uso |

Guardar uma carta permitida retira aquela unidade da circulação. A autorização expressa de venda se refere ao Habeas Corpus. O nome Compra Livre, sozinho, não esclarece preço, alvo ou direito de tomar um bem ocupado.

~~~mermaid
flowchart TD
    A{Como chegou?} -->|Movimento comum| B[Visita sem punição]
    A -->|Ordem do tabuleiro ou carta| C[Detido]
    A -->|Terceira dupla| C
    C --> D{Usar Habeas Corpus?}
    D -->|Sim| E[Devolver carta e sair]
    D -->|Não ou sem carta| F[Tentar dupla na vez de jogar]
    F --> G{Saiu dupla?}
    G -->|Sim| H[Liberado sem pagar]
    G -->|Não| I{Terceira falha?}
    I -->|Não| J[Aguardar a próxima vez]
    J --> D
    I -->|Sim| K[Pagar fiança de 50 mil]
    K -->|Quitou| H2[Liberado]
    K -->|Faltou caixa| L[Resolver dívida na seção 7]
~~~

O manual situa a fiança de **$ 50.000** na terceira tentativa frustrada. Pagar depois de apenas uma rodada perdida pertence às variantes. **[Aberto]** O texto não explica se a dupla de saída também desloca o peão, se gera outra jogada ou quando se volta a andar após pagar. Também não detalha o alcance da restrição sobre administrar bens na prisão.

## 5. Mercado

A compra do banco depende do destino do peão, salvo efeitos especiais. **Uma proposta a outro jogador pode surgir a qualquer momento**, mesmo sem ter parado no terreno. O preço da negociação é acordado entre as partes.

~~~mermaid
flowchart TD
    A[Escolher terreno de outro dono] --> B{Tem construções?}
    B -->|Sim| C{Dono aceita desfazer as obras?}
    C -->|Não| D[Encerra sem transferir]
    C -->|Sim| E[Banco recompra obras por metade]
    E --> F{Há hipoteca?}
    B -->|Não| F
    F -->|Sim| G[Ver autorização e condições da hipoteca]
    F -->|Não| H[Propor preço]
    H --> I{Há acordo?}
    I -->|Renegociar| H
    I -->|Não| J[Título fica com o dono]
    I -->|Sim| K{Comprador consegue pagar?}
    K -->|Não| J
    K -->|Sim| L[Transferir dinheiro e título]
    L --> M[Reavaliar grupos dos dois participantes]
~~~

**Onde existe risco.** Se o dono vender as obras ao banco e a negociação depois fracassar, a venda anterior já ocorreu. O manual não prevê restauração automática. Exemplo hipotético — duas casas de $ 40.000 custaram $ 80.000. Desmontá-las recupera $ 40.000. Uma proposta de $ 150.000 pelo terreno renderia ao vendedor $ 190.000 em caixa ao todo, com $ 40.000 vindos do banco.

**Limites.** O dono precisa autorizar qualquer negociação de seu título hipotecado. A autorização, por si só, não esclarece como transferir o ônus. O manual não define uma operação de troca simultânea de pacotes, promessas de aluguel futuro ou contrapropostas vinculantes. Empréstimos são vedados.

## 6. Obras

~~~mermaid
flowchart TD
    A[Quero construir] --> B{Minha vez e grupo de terrenos completo?}
    B -->|Não| C[Aguardar a vez ou completar o grupo]
    B -->|Sim| D{Nível no terreno escolhido}
    D -->|Até três casas| E{Outros têm ao menos o nível atual?}
    D -->|Quatro casas| F{Todos chegaram a quatro?}
    D -->|Hotel| G[Limite atingido]
    E -->|Não| H[Melhorar os terrenos atrasados]
    F -->|Não| H
    E -->|Sim| I{Há peça e dinheiro?}
    F -->|Sim| I
    I -->|Não| J[Adiar a obra]
    I -->|Sim| K[Pagar custo do título e atualizar aluguel]
~~~

- Companhias não recebem construções. No terreno, o percurso é vazio, uma a quatro casas, depois um hotel. O hotel ocupa o último nível com a peça adicional empilhada. Limite de um por terreno.
- Num grupo com níveis **2, 1, 1**, pode-se elevar qualquer um dos dois menores. Subir o primeiro para três exige levar ambos os demais a dois. Em **4, 4, 3**, ainda não cabe hotel.
- Sem peças no banco, aguardar até que outras pessoas devolvam material e comprar na própria vez. Não há reserva automática descrita.
- Adiar a construção conserva o dinheiro e a renda atual. A venda de obras ao banco recupera metade do preço correspondente. **[Aberto]** Não há procedimento completo para a desmontagem parcial de hotéis ou para o equilíbrio das obras durante vendas.

## 7. Dívidas

**Hipotecar.** O dono entrega ao banco o título de uma companhia ou de um terreno sem construções e recebe o valor indicado. Enquanto durar a hipoteca, ninguém recolhe aluguel ali. O resgate é opcional, na vez do dono, pelo principal acrescido de 20%. Para um principal hipotético de $ 75.000, o resgate custa $ 90.000. Sem resgate, o título continua onerado.

**Obrigação vencida.** Uma compra opcional pode ser recusada. Uma dívida já gerada precisa ser resolvida. O manual prescreve uma sequência de recursos. A cada entrada de dinheiro, verificar se já basta e interromper a liquidação assim que for possível pagar.

~~~mermaid
flowchart TD
    A[Identificar devedor, credor e valor] --> B{Caixa suficiente?}
    B -->|Sim| P[Pagar e retomar a jogada]
    B -->|Não| C[Vender obras ao banco por metade]
    C --> D{Basta?}
    D -->|Sim| P
    D -->|Não| E[Hipotecar títulos elegíveis]
    E --> F{Basta?}
    F -->|Sim| P
    F -->|Não| G[Procurar compradores entre jogadores]
    G --> H{Houve interesse?}
    H -->|Sim| I[Concluir vendas consentidas]
    H -->|Não| J[Vender ao banco pelo preço do tabuleiro]
    I --> K{Já cobre a dívida?}
    J --> K
    K -->|Sim| P
    K -->|Não e há bens negociáveis| G
    K -->|Não e esgotou recursos| L[Falência e acerto final]
~~~

Se uma etapa não tiver bens elegíveis, avançar. **[Leitura]** Interesse sem acordo não gera receita. Se ninguém fechar negócio, aplicar a alternativa do banco aos títulos disponíveis. A recompra de **obras pela metade** e a de **terrenos pelo preço de tabuleiro em emergência** são operações diferentes.

**Exemplo de recuperação.** Caio deve $ 180.000 e tem $ 60.000. Vende duas casas de $ 50.000 cada e recupera $ 50.000 no total. Faltam $ 70.000. Hipoteca uma companhia por $ 80.000, paga a dívida inteira e fica com $ 10.000. O resgate futuro custará $ 96.000. Ele continua na partida.

**Falência.** O credor recebe o caixa restante. Os títulos hipotecados ficam com o banco, que repassa ao credor os valores obtidos na liquidação. A parcela não coberta vira perda do credor. Não se cria um empréstimo para cobrir a diferença. **[Aberto]** O texto não especifica como apurar esse repasse em todos os casos. Não contar automaticamente o dinheiro da hipoteca duas vezes.

## 8. Fim da partida

~~~mermaid
flowchart TD
    A[Acerto de uma falência] --> B{Quantos permanecem solventes?}
    B -->|Um| C[Declarar vencedor]
    B -->|Mais de um| D[Continuar com os participantes ativos]
    E[Limite de tempo combinado] --> F[Liquidar patrimônio para comparar saldos]
    F --> G{Empate na liderança?}
    G -->|Sim| H[Desempatar nos dados]
    G -->|Não| I[Maior saldo vence]
~~~

O ramo do relógio só vale se combinado. O manual oferece as seguintes **variantes**, que podem ser selecionadas separadamente.

| Variante | Mudança em relação à partida normal |
|---|---|
| Final por riqueza | Comparar dinheiro após vender títulos e construções ao banco. Combinar o gatilho de encerramento. |
| Hotel antecipado | Permitir hotel a partir de três casas. |
| Distribuição inicial | Sortear todos ou parte dos títulos em quantidades iguais. Cada pessoa paga ao banco pelos que decidir adquirir. |
| Fiança antecipada | Permitir pagamento depois de uma rodada sem jogar. |
| Contra o relógio | Fixar duração, por exemplo uma hora. Ao final, liquidar, comparar e desempatar com dados. |
| Leilão inicial pelo aplicativo | Escolher previamente uma quantidade de terrenos e leiloá-los antes do primeiro turno. A partida prossegue com os arremates feitos. É um modo específico do aplicativo. |

## 9. Lacunas

A fonte principal descreve as regras gerais. Ela não reproduz todas as faces dos títulos, das cartas e do percurso. Por isso, este documento cobre as famílias de ações e identifica as dependências que impedem afirmar que cada situação foi verificada.

| Pergunta sem resposta completa | O que consultar ou combinar antes de jogar |
|---|---|
| Quanto custa cada terreno e quanto rende por nível? | Ler o título e a posição correspondente. Conferir também os dois valores fiscais no tabuleiro. |
| O que faz exatamente cada uma das 32 cartas? | Conferir as faces da mesma edição, sobretudo Compra Livre, deslocamentos e cobranças coletivas. |
| Uma carta leva a uma companhia sem rolagem aplicável. Qual soma usar? | Verificar se a carta manda rolar. Sem instrução, combinar a regra antes da partida. |
| A prisão permite cobrar, negociar ou construir? | Separar os direitos do proprietário da regra de deslocamento. Esclarecer também a jogada de saída. |
| Uma hipoteca bloqueia a cor ou o bônus das seis companhias? | O bloqueio da cobrança no próprio título é claro. Os efeitos nos demais exigem interpretação. |
| Posso vender o único terreno vazio de um grupo com obras? | O texto fala do terreno negociado. Não descreve a situação das obras remanescentes após dividir o grupo. |
| Uma venda ocorre enquanto outro peão chega. Quem cobra? | Não há instante formal de corte nem prioridade para propostas concorrentes. |
| Como tratar vários credores, cartas guardadas por falido ou empate inicial? | Combinar uma ordem de resolução. O desempate por dados é explícito para o modo cronometrado. |

---

# Parte II · Oficina de um jogo original

## 10. Projeto digital

**Direção sugerida** — um mercado de bairros entre amigos. Jogo gratuito, online, de código aberto, pensado para computador e com espaço para celular. Começar com 2 a 4 pessoas por sala privada. Quantidade de pessoas, duração e tecnologia são hipóteses de trabalho.

A primeira pergunta para o teste é se um jogador que está esperando a vez encontra algo interessante para fazer sem interromper os demais. Para descobrir isso, vale testar primeiro a negociação em uma cidade própria, com poucos bairros, sem depender de um percurso, dados ou cartas.

| Questão | Referência de mesa | Hipótese para o novo jogo |
|---|---|---|
| Como nasce uma oportunidade? | Parada em bem livre ou oferta direta | A prefeitura abre lotes em uma vitrine comum a cada rodada |
| Quem pode propor? | Qualquer participante pode abordar outro | Qualquer pessoa ativa pode montar uma oferta, mesmo fora da vez |
| Como vender um prédio? | Desmontar as obras antes da venda | Transferir terreno e prédio juntos, com o nível visível |
| Por que aceitar? | Obter liquidez ou completar um grupo | Trocar receita futura por dinheiro, outro lote ou uma combinação |
| Quem paga pelos imóveis? | Visitantes geram cobrança | Moradores geram renda conforme a demanda pública de cada bairro |
| Quando acaba? | Normalmente por falência | Após seis ciclos de mercado, sem eliminar amigos durante o teste |

### Um ciclo jogável em papel

1. **Abrir a cidade.** Desenhar três bairros com quatro lotes cada. Dar dois lotes de bairros diferentes e 100 créditos a cada pessoa. Distribuir alternando a ordem na segunda escolha. Os lotes restantes ficam na prefeitura. Mostrar todos os saldos e lotes.
2. **Anunciar a demanda.** Cada bairro recebe demanda 1, 2 ou 3. Usar cada valor uma vez por ciclo e alternar os valores entre bairros em ordem circular. Mostrar a previsão do próximo ciclo. Cada bairro passa duas vezes por cada valor ao longo dos seis ciclos.
3. **Investir.** Cada pessoa tem uma ação em sua vez. Pode comprar um lote disponível por 40, melhorar um lote próprio por 20 ou passar e manter o caixa. Máximo de duas melhorias por lote. Mudar quem começa a cada ciclo. Sem estoque de lotes, restam melhorar ou passar.
4. **Negociar.** Durante a fase de investimentos, qualquer dupla pode negociar, inclusive quem já agiu. Uma troca não consome a ação de investimento. Depois da última ação, abrir uma janela final de 30 segundos para acordos. Fechar pendências antes da renda. Para o primeiro teste em papel, usar um cronômetro comum.
5. **Receber.** Para cada lote, pagar ao dono no fechamento **demanda × (1 + melhorias)**. Acrescentar **2 créditos por bairro** em que a pessoa tenha ao menos dois lotes. Esse bônus ocorre uma vez por bairro. A prefeitura é a fonte da renda e não participa da classificação.
6. **Encerrar ou repetir.** Depois da sexta renda, somar caixa, 30 por lote e 10 por melhoria. Maior total vence. Em empate, ganha quem estiver presente em mais bairros. Persistindo, dividir a vitória. Não há crédito, saldo negativo nem dívida obrigatória neste ensaio.

**Por que esses números?** Um lote comprado por 40 recupera 30 no fechamento. Se for adquirido no primeiro ciclo, a demanda total dos seis ciclos rende 12 sem melhorias. O ganho isolado fica em 2. Uma melhoria de 20 recupera 10 no fim e também gera 12 se feita no início. Comprar tarde pode ser ruim, mas completar um par ou trocar um lote muda a conta. A margem pequena é proposital para testar se as pessoas negociam. Se todos passarem nos ciclos finais, revisar o valor de revenda e a demanda antes de acrescentar novas regras.

## 11. Fluxo da sala e das propostas

~~~mermaid
flowchart TD
    A[Criar sala privada] --> B[Entrar por convite e escolher nome]
    B --> C{De duas a quatro pessoas prontas?}
    C -->|Não| B
    C -->|Sim| D[Distribuir lotes e abrir ciclo]
    D --> E[Mostrar demanda e liberar propostas]
    E --> F[Comprar, melhorar ou passar]
    F --> G{Todos agiram?}
    G -->|Não| F
    G -->|Sim| H[Janela final de ofertas]
    H --> I[Expirar pendências e pagar renda]
    I --> J{Sexto ciclo?}
    J -->|Não| K[Alternar demanda e primeiro jogador]
    K --> E
    J -->|Sim| L[Exibir resultado e histórico]
~~~

**Interface de computador.** Mostrar o mapa no centro, o caixa e a renda prevista no topo e as negociações numa lateral recolhível. Clicar em um lote revela dono, melhorias e impacto na renda. A ação “Propor compra” abre um comparativo do que cada lado entrega e recebe. Uma proposta recebida não deve cobrir o botão de jogar. No celular, o mesmo comparativo pode ocupar uma tela própria.

~~~mermaid
flowchart TD
    A[Selecionar pessoa, lotes e dinheiro] --> B{Proposta válida?}
    B -->|Não| C[Mostrar motivo e permitir edição]
    C --> A
    B -->|Sim| D[Enviar versão numerada]
    D --> E{O que ocorreu primeiro?}
    E -->|Recusa ou cancelamento| F[Encerrar sem transferência]
    E -->|Fim da janela| F
    E -->|Contraproposta| G[Encerrar versão e inverter os papéis]
    G --> A
    E -->|Aceite| H{Servidor confirma condições atuais?}
    H -->|Não| I[Invalidar e explicar o conflito]
    H -->|Sim| J[Transferir tudo em uma operação]
    J --> K[Atualizar previsões e demais propostas]
~~~

| Evento | Regra proposta | Consequência |
|---|---|---|
| Montar | Duas pessoas diferentes. Cada lado entrega algo. Dinheiro em apenas uma direção e ao menos um lote na operação. | Impede doações diretas e propostas vazias. Permite dinheiro por lote, permuta e permuta com diferença em dinheiro. |
| Enviar | Uma proposta aberta por dupla. Ofertas não congelam saldo ou propriedade. | O destinatário pode ignorar sem impedir o turno. |
| Contrapor | Quem recebeu altera os termos e envia nova versão. | A versão antiga deixa de aceitar comandos. A outra pessoa precisa consentir. |
| Recusar ou retirar | Destinatário recusa ou autor cancela antes do aceite confirmado. | Nenhuma mudança patrimonial. |
| Aceitar | Revalidar fase, versão, participantes, titularidade, melhorias e fundos. | Se qualquer condição falhar, nada muda de mãos. Mostrar o motivo. |
| Aceites concorrentes | Processar em ordem no servidor da sala. | O primeiro válido vence. Invalidar ofertas incompatíveis, inclusive as que ficaram sem saldo. |
| Fechar ciclo | O servidor encerra as propostas abertas antes de calcular a renda. | Aceite tardio é rejeitado. Uma venda concluída não pode ser desfeita por desconexão. |
| Perder conexão | Manter o lugar, permitir retorno e sincronizar o estado. Propor limite de 60 segundos para a ação, seguido de passe automático. | Sem aceite automático. Quem permanece ausente conserva os bens e recebe renda. Se todos saírem, pausar a sala. |

### Exemplo de uma contraproposta

Lia tem 55 créditos e um lote no Porto. Rui tem 20 e outro lote no Porto com uma melhoria. A demanda local é 3. Nenhum tem outro lote nesse bairro. Lia oferece 35 pelo lote de Rui. Ele pede 45. A primeira proposta perde a validade.

| Resultado | Caixa de Lia | Caixa de Rui | Renda de Lia no Porto | Renda de Rui no Porto |
|---|---:|---:|---:|---:|
| Recusam ou deixam expirar | 55 | 20 | 3 | 6 |
| Lia aceita 45 | 10 | 65 | 11 | 0 |

A renda de Lia passa a ser 3 pelo primeiro lote, 6 pelo segundo e 2 pelo par. Rui recebe dinheiro suficiente para comprar outro lote se ainda tiver ação e houver estoque. Se antes do aceite Lia gastar 20 numa melhoria, sobram 35. O servidor rejeita a compra de 45 e preserva os dois patrimônios.

## 12. O que observar nas partidas

| Risco | Sinal na mesa | Primeira mudança a experimentar |
|---|---|---|
| Ninguém vende | Muitas recusas, mesmo com dinheiro sobrando | Mostrar o custo de oportunidade e permitir marcar lotes de interesse |
| Um amigo decide o vencedor | Transferências muito baratas no fim | Mostrar o efeito sobre a pontuação e manter registro público dos acordos fechados |
| O líder dispara | O bônus de pares concentra renda cedo | Comparar partidas com e sem o bônus |
| Dois jogadores travam o mercado | Um recusa tudo e o outro só passa | Testar uma oferta de recompra da prefeitura |
| Fim sem decisões | Todos passam nos ciclos 5 e 6 | Comparar quatro e seis ciclos e medir a quantidade de decisões úteis |
| Excesso de interrupções | Pessoas param a vez para ler ofertas | Agrupar avisos e limitar reenvios por dupla |

**Anotar por partida** — número de participantes, duração, tempo de espera, propostas enviadas, contrapropostas, vendas concluídas, passes por ciclo e diferença entre as duas primeiras pontuações. Depois perguntar separadamente qual acordo cada pessoa recusou, por quê e o que a faria mudar de ideia.

## 13. Arquitetura

Começaria com **Rust no servidor e uma interface web responsiva**. Para o grupo de amigos, compartilhar um link facilita organizar um teste. A interface pode usar HTML, CSS e TypeScript. Se a preferência for concentrar o projeto em Rust, avaliar uma interface em Rust/WebAssembly depois de validar o mercado.

| Bloco sugerido | Responsabilidade |
|---|---|
| `crates/domain` | Regras puras de propriedade, ações, ofertas, ciclos, renda e pontuação. Recebe estado e comando e produz eventos ou erro. Sem rede nem tela. |
| `crates/server` | Uma fila por sala, sessões, relógio, reconexão e validação. Rust com Tokio e Axum, usando WebSocket para comunicar alterações. |
| `web` | Exibir a cidade e as previsões, enviar intenções e recuperar o estado confirmado ao reconectar. |
| `tests` | Reproduzir partidas de exemplo e conferir invariantes após cada ação. |
| `docs` | Manter decisões, regras do protótipo, resultados dos testes e histórico de mudanças. |

O servidor resolve um comando por vez em cada sala. Para aceitar uma oferta, recebe o identificador da oferta, a versão e um identificador único do pedido. Confere quem enviou, valida a operação inteira e registra um único resultado. Uma repetição por falha de rede recebe a mesma resposta. Só depois da confirmação as telas alteram os saldos.

**Escopo inicial.** Primeiro simular o mercado localmente. Depois conectar duas abas, testar com amigos em redes diferentes e registrar partidas para recuperação. Adiar ranking, chat de voz, aplicativos nativos, contas permanentes e gráficos 3D. Usar nome, arte, cidade e eventos próprios. Como ponto de partida para o código aberto, avaliar MIT e documentar separadamente a origem e a licença dos recursos visuais. Jogar gratuitamente ainda pode gerar custo de hospedagem. Prever instruções para hospedar o servidor por conta própria.

## 14. Testes

| Caso | Ação | Resultado esperado no protótipo |
|---|---|---|
| T01 | Passar sem investir | Caixa e lotes intactos até a renda. Ainda pode negociar. |
| T02 | Tentar comprar por 40 com saldo 39 | Erro sem gasto nem consumo de ação. |
| T03 | Aceitar uma permuta com diferença em dinheiro | Ambos os lotes e o dinheiro mudam juntos. As melhorias acompanham cada lote. |
| T04 | Aceitar versão anterior após contraproposta | Rejeitar. A nova versão segue disponível. |
| T05 | Duas pessoas aceitam ofertas sobre o mesmo lote | Uma transferência. A segunda recebe o motivo da invalidação. |
| T06 | Melhorar um lote já oferecido | Invalidar a oferta antiga. Exigir consentimento para o novo estado. |
| T07 | Repetir um aceite após perder a resposta | Recuperar o resultado anterior sem novo débito. |
| T08 | Encerrar ciclo com proposta pendente | Expirar a proposta e pagar uma única vez ao dono confirmado. |
| T09 | Reconectar depois de uma venda | Mostrar titularidade, caixa, ciclo e tempo atuais. |
| T10 | Encerrar o sexto ciclo em empate | Comparar diversidade de bairros e dividir a vitória se necessário. |
| T11 | Tentar melhorar pela terceira vez | Recusar e manter a ação disponível. |
| T12 | Deixar esgotar o prazo de ação | Passar a vez sem vender bens nem aceitar propostas. |

**Conferências permanentes.** Cada lote tem exatamente um titular, incluindo a prefeitura. Nenhum saldo fica negativo. Uma troca entre amigos conserva a soma dos caixas. Compras e melhorias retiram créditos dos jogadores, a renda os adiciona. Um lote vendido antes do fechamento só rende ao novo dono.

**Primeiro experimento recomendado.** Fazer duas partidas com o mesmo grupo e a mesma distribuição inicial. Na primeira, permitir apenas vendas por dinheiro. Na segunda, liberar pacotes com dinheiro e lotes. Manter os demais parâmetros. Comparar acordos fechados, tempo de espera e relatos dos jogadores. A decisão seguinte é se a liberdade extra de negociação justifica a complexidade da tela.

---

## Fontes e alcance

1. [Estrela · Manual Banco Imobiliário App, PDF de 2016](https://estrela.vteximg.com.br/arquivos/Manual-Banco-Imobiliario-App.pdf) — fonte primária da Parte I. Na primeira página estão negociação, hipoteca, dívida, falência e variantes. Na segunda estão preparação, movimento, detenção, títulos e obras.
2. [Estrela · Central de manuais](https://www.estrela.com.br/central-de-manuais) — identificação da edição e distinção em relação ao Super Banco Imobiliário.
3. [Estrela · Banco Imobiliário tradicional](https://www.estrela.com.br/produto/banco-imobiliario-grande-150398) — contexto comercial da família de jogos. Os valores deste estudo seguem o PDF identificado acima.
4. [Axum · WebSocket](https://docs.rs/axum/latest/axum/extract/ws/index.html) — referência técnica para a alternativa de servidor sugerida.

A Parte II é um rascunho autoral. Valores, prazos e incentivos ainda precisam de teste com pessoas. Nenhuma tecnologia ou regra proposta está fechada.
