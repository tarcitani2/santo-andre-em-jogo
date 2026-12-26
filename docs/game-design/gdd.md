# Santo André em jogo
## Documento de design e desenvolvimento · v0.2

**24 de dezembro de 2026 · Windows · 2 a 8 amigos · 45 a 90 minutos como meta**  
Nome de trabalho. Projeto independente, gratuito e de código aberto. Esta é uma especificação. Não há jogo compilado nesta entrega.

> A melhor hora da partida é ouvir alguém dizer “Espera, eu pago mais!” e ter dez segundos para transformar a provocação numa oferta.

**Leitura rápida** — [Abrir uma sala](#abrir-uma-sala) · [40 decisões](#registro-das-40-decisões) · [Partida](#partida) · [Negociação](#negociação) · [Economia](#economia) · [Conexão](#conexão) · [Engenharia](#engenharia) · [Memória](#memória) · [Testes](#testes)

O caderno Banco-Imobiliario-Regras-e-Fluxos.markdown permanece como pesquisa histórica da mesa. Este documento substitui as hipóteses da Parte II daquele rascunho. Saem a vitrine de lotes, a renda por demanda a cada ciclo, o limite de seis ciclos e o cliente web. Entram percurso fechado, dados, aluguéis, negociações públicas e instalação para Windows.

O registro abaixo reúne as escolhas da entrevista. As seções seguintes detalham uma **proposta de funcionamento** para as testar. Onde falta decisão, a indicação **Em aberto** evita promover uma sugestão a regra definitiva.

## Abrir uma sala

A referência de usabilidade é o fluxo de [abrir uma partida em LAN no Minecraft Java](https://help.minecraft.net/hc/pt-br/articles/4410317081741). Aqui a reunião acontece antes da primeira jogada, para que todos tenham as mesmas oportunidades. Não é necessário administrar um servidor pelo terminal.

| Quem joga | Caminho na interface proposta |
|---|---|
| Grupo | Instalar o jogo. Se estiverem em casas diferentes, entrar na mesma rede virtual por uma ferramenta externa combinada pelo grupo. |
| Anfitrião | Selecionar **Multiplayer → Criar partida → Abrir na rede local**. Escolher a interface virtual, conferir a lotação, senha, duração e vitória. A interface de rede é uma opção técnica, separada das regras da sala. |
| Jogo | Iniciar o servidor no PC do anfitrião. Conectar o próprio anfitrião como jogador. Mostrar **Sala aberta** e o botão **Copiar endereço** com o IP virtual e a porta efetivamente usados. |
| Amigos | Abrir **Multiplayer → Partidas na rede**. Selecionar a sala detectada ou **Conexão direta** e colar, por exemplo, `10.42.0.8:40240`. Esse endereço é ilustrativo. |
| Sala de espera | Validar compatibilidade, senha e vaga. Escolher o personagem, conferir as condições de vitória e marcar **Pronto**. O anfitrião inicia com 2 a 8 pessoas. |
| Saída | Um convidado pode voltar à mesma sessão enquanto ela existir. O anfitrião recebe aviso antes de encerrar a sala para todos. |

A descoberta automática é uma conveniência. Redes virtuais podem não encaminhar os anúncios de descoberta. A conexão por endereço é o caminho principal de teste e precisa funcionar mesmo com a lista vazia. O código da rede virtual, o endereço do servidor e a senha da sala têm funções diferentes. O jogo só deve copiar o endereço.

~~~mermaid
flowchart TD
    A[Multiplayer] --> B{Criar ou entrar?}
    B -->|Criar| C[Iniciar servidor e mostrar endereço]
    C --> D[Sala de espera]
    B -->|Entrar| E{Sala encontrada?}
    E -->|Sim| F[Selecionar sala]
    E -->|Não| G[Colar IP virtual e porta]
    F --> H{Conexão e entrada válidas?}
    G --> H
    H -->|Sim| D
    H -->|Não| I[Explicar o erro e permitir nova tentativa]
    I --> E
    D --> J{Grupo pronto?}
    J -->|Sim| K[Iniciar partida]
    J -->|Não| D
~~~

## Registro das 40 decisões

### Mesa e patrimônio

| Nº | Escolha | Regra escolhida |
|---|---|---|
| 01 | D | Partida caótica e divertida entre amigos. Favorecer blefes, viradas e rivalidades. |
| 02 | Tradicional | Dados, turnos e percurso fechado pelas ruas de Santo André. |
| 03 | D | Cores por bairro, ruas reais, valores inspirados no mercado e geografia adaptada ao equilíbrio. |
| 04 | B | 40 posições, 24 ruas em 8 bairros de 3 ruas, 2 a 8 jogadores (eram 6 até 25/12/2026). Duração desejada de 45 a 90 minutos. |
| 05 | D | Compra e venda com obras, pacotes, permutas, doações, sociedades, parcelas, garantias e participação na renda. Contratos formais vinculam as partes. Promessas verbais podem ser quebradas. |
| 06 | B ajustada | Donos, obras e hipotecas são públicos. Saldos, patrimônio total, dívidas acumuladas e mão de cartas são privados. A decisão 21 tornou públicas as ofertas formais e suas condições. |
| 07 | A | Recusou a compra do banco, a rua continua livre até nova oportunidade. Sem leilão. |
| 08 | D | Empreendimentos residenciais, comerciais, industriais ou de entretenimento, com diferentes riscos e efeitos de eventos. |
| 09 | A ajustada | O dono do bairro completo pode construir. Quem não controla as três ruas precisa de autorização dos demais proprietários. Uma obra por turno, só ao parar de novo na própria rua (25/12/2026). |
| 10 | A | Autorização simples, gratuita ou negociada. Obra e receita pertencem ao investidor, salvo contrato de renda separado. |
| 11 | A revista | Quem autorizou não volta atrás, mas a permissão acaba quando qualquer uma das duas ruas muda de dono (25/12/2026; antes era permanente). |
| 12 | D | Cobrar, reduzir, perdoar, parcelar, aceitar bens, criar dívida com juros ou negociar imunidade futura. |
| 13 | D | Crédito bancário com limite, histórico, juros variáveis e inflação. Empréstimos privados, garantias, execução e negociação de dívidas. |
| 14 | D | Antes da eliminação, os adversários podem oferecer resgate. Sem solução suficiente, falência definitiva. |
| 15 | A | Na falência, os títulos remanescentes voltam ao banco, as construções são demolidas e o valor paga os credores na proporção de cada dívida (25/12/2026). Eles podem sofrer perdas. |

### Eventos, partida e comunicação

| Nº | Escolha | Regra escolhida |
|---|---|---|
| 16 | E | Eventos individuais, econômicos e municipais, oportunidades, investigações e sabotagem. |
| 17 | D | Cartas secretas com limite de mão, compra, venda, troca, ataque, defesa e reação de terceiros. |
| 18 | B ajustada | Preso recebe aluguel, mas não anda, compra, vende nem constrói. Outro jogador pode pagar sua fiança. |
| 19 | E | Anfitrião escolhe ou combina sobrevivência, prazo, meta de patrimônio e domínio de bairros. |
| 20 | A | Apenas lotação, senha, duração e condições de vitória na configuração da partida. |
| 21 | D revisada | Propostas públicas. Após o aceite inicial há 20 segundos para intervenção (eram 10 até 25/12/2026), e cada lance deixa tempo para resposta. O proprietário conserva a decisão final. |
| 22 | A | Conversa por Discord ou outra ferramenta externa. A interface registra ofertas e contratos. |

### Cidade e personagens

| Nº | Escolha | Direção escolhida |
|---|---|---|
| 23 | Revisada em 24/12/2026 | Só o tabuleiro em 3D, sobre uma mesa e pouco carregado. O resto é 2D. |
| 24 | B | Câmera cinematográfica automática acompanha peões, obras, negócios e eventos. |
| 25 | Revisada em 24/12/2026 | Peões com o rosto de cada um andam no tabuleiro; os personagens reagem em 2D. |
| 26 | Revisada em 24/12/2026 | Personagens pré-definidos em traço de anime, sem personalização. |
| 27 | A ajustada | Reações automáticas com bastante deboche e provocação. Exemplo sugerido — aplaudir ironicamente uma proposta recusada. |
| 28 | C | Humor varia da ostentação à confiança, nervosismo e desespero conforme a situação financeira. |
| 29 | B | Dia e noite alteram a iluminação sem mudar preços ou rendimentos. |
| 30 | C | Chuva, neblina, enchente, tempestade ou apagão acompanham eventos. O efeito financeiro pertence ao evento e só se aplica uma vez. |

### Economia e tecnologia

| Nº | Escolha | Regra escolhida |
|---|---|---|
| 31 | B | Selecionar oito bairros com diversidade socioeconômica, incluindo regiões residenciais, industriais, comerciais, populares e de alto valor. |
| 32 | D | Valores reais adaptados ao jogo. Investimentos locais, vizinhança e crises influenciam a cotação. Manter histórico durante a sessão. |
| 33 | B | Quatro companhias ligadas a automóveis, transporte ferroviário, shopping center e indústria química. |
| 34 | C | Reais, valores abreviados na tela e exatos antes de confirmar. R$ 2,5 mi iniciais e ruas de R$ 150 mil a R$ 1,5 mi são hipóteses. |
| 35 | A | Salário fixo por volta. Não há profissão nem bônus de salário por riqueza. |
| 36 | D | Equilíbrio por interação, alianças, boicotes, sabotagens e crises. Sem ajuda ou punição automática por posição financeira. |
| 37 | D | Espera de 60 segundos, piloto automático conservador e votação de remoção após 5 minutos desconectado. |
| 38 | A | Sem salvamento. Reconexão vale apenas na sessão ativa. |
| 39 | A | Windows com instalador, projeto aberto, Godot 4, GDScript tipado e Rust via GDExtension. Memória compartilhada pelos agentes. |
| 40 | C | Servidor local no PC de quem cria a partida. Amigos em redes diferentes usam uma rede virtual comum. |

## Partida

**Distribuição sugerida para teste.** As 24 ruas e os quatro setores estão definidos. A distribuição das outras 12 casas ainda pode mudar.

| Casa | Quantidade | Resolução proposta |
|---|---:|---|
| Rua | 24 | Livre permite compra. Própria abre gestão. De terceiro gera análise de aluguel. |
| Companhia | 4 | Livre permite aquisição. De terceiro aplica a tarifa do setor. Própria não cobra. |
| Sorte ou Revés | 4 | Resolver carta imediata ou guardar carta estratégica até o limite. |
| Evento municipal | 2 | Aplicar efeito na cidade e sincronizar clima. |
| Imposto e restituição | 2 | Uma posição de débito, outra de crédito. |
| Início | 1 | Creditar uma única vez por volta válida, inclusive quando parar ali. |
| Prisão e ordem de prisão | 2 | Uma é visita. A outra envia à detenção. |
| Feriado | 1 | Sem obrigação adicional. |
| **Total** | **40** | **Percurso único** |

~~~mermaid
flowchart TD
    A[Começar turno] --> B{Está preso?}
    B -->|Sim| C{Saída autorizada ou fiança paga?}
    C -->|Não| Z[Conferir vitória e avançar a vez]
    C -->|Sim| D[Lançar dados]
    B -->|Não| D
    D --> E[Andar e verificar salário]
    E --> F{Destino}
    F -->|Rua ou companhia| G{Situação do título}
    G -->|Livre| H[Comprar ou deixar no banco]
    G -->|Próprio| I[Consultar ou administrar]
    G -->|Terceiro| J[Conferir isenção e resolver aluguel]
    F -->|Evento ou carta| K[Aplicar efeito e reações]
    F -->|Outra casa| L[Resolver instrução local]
    H --> M[Resolver pendências]
    I --> M
    J --> M
    K --> M
    L --> M
    M --> Z
~~~

**Em aberto** — regra de duplas, valor do salário, preço da fiança, saída por carta ou dados, tempo comum de turno e momento de construção. A pergunta 21 resolveu a intervenção nas ofertas, mas não fixou o relógio do turno. Para a primeira simulação, usar uma rolagem por vez, sem bônus, e registrar um eventual teste com duplas separadamente.

**Construção.** Verificar posse do lote, liberdade para construir, controle da cor ou permissões válidas, custo e saldo. Faltou autorização, oferecer negociação ao dono que falta. Recusa mantém o lote intacto. Aprovada a obra, registrar tipo, custo e impacto local. Venda normal preserva o empreendimento. Falência demole. Falta decidir se um lote ainda no banco impede autorização.

## Negociação

A oferta deve mostrar quem dá e quem recebe cada bem, valor exato, parcelas, vencimentos, juros, garantias, participação na renda e prazo de eventuais isenções. Uma conversa externa continua informal até que as partes registrem os termos no jogo.

~~~mermaid
flowchart TD
    A[Publicar oferta válida] --> B{Resposta do dono}
    B -->|Recusar ou retirar oferta| C[Encerrar sem transferência]
    B -->|Contrapor| D[Publicar nova versão]
    D --> B
    B -->|Aceite inicial| E[Abrir 10 segundos de intervenção]
    E --> F{Recebeu concorrentes?}
    F -->|Não| G[Validar oferta inicial]
    F -->|Sim| H[Dono compara ofertas completas]
    H -->|Mantém ou troca| I[Validar oferta escolhida]
    H -->|Desiste| C
    G --> J{Condições ainda válidas?}
    I --> J
    J -->|Sim| K[Executar acordo inteiro uma vez]
    J -->|Não| L[Explicar impedimento sem transferir bens]
~~~

**Exemplo.** João aceita inicialmente R$ 300 mil de Gustavo pela Rua das Figueiras. Aos 7 segundos, Bia oferece R$ 350 mil. Aos 9, Pedro oferece R$ 200 mil e uma rua que completa o bairro de João. O painel compara as três opções. João pode escolher Pedro. Até o fechamento, nenhum saldo ou título mudou de mãos.

**Convenções propostas para o primeiro teste**

- O servidor marca o prazo. Aceitar intervenções recebidas antes do limite. O cronômetro não reinicia a cada lance. A escolha final entre termos já publicados não abre outra janela.
- Sem concorrentes, confirmar a oferta pré-aceita se ainda for válida. Com concorrentes, aguardar decisão explícita. Se o dono desconectar, não permitir que o piloto aceite um contrato.
- Uma alteração material exige nova versão e consentimento. Propostas concorrentes podem coexistir. Só a primeira execução válida pode transferir o mesmo bem. Se faltar saldo, informar que a oferta perdeu validade sem divulgar o saldo.
- Pausar a rolagem durante a janela pública para que todos assistam. Manter o painel legível quando a câmera mudar. Medir o tempo de espera antes de adotar essa pausa definitivamente.
- **Em aberto** — aplicar a janela também a cartas, crédito, fianças e doações? Para começar, usar somente negócios que transferem rua ou companhia. Identificar qual participante decide em permutas com vários donos.

**Privacidade.** A mesa vê o contrato ofertado e os negócios fechados. O servidor envia separadamente saldo, dívidas totais e cartas de cada pessoa. Uma carta colocada à venda revela apenas o item ofertado. A animação de personalidade pode sugerir dificuldade financeira. Evitar que uma animação revele um limite exato de saldo. O anfitrião opera o servidor e, por isso, o modelo pressupõe confiança entre amigos.

## Economia

**Três valores distintos por imóvel.** A cotação é uma referência pública para avaliar o patrimônio. O preço de venda é livre entre jogadores. O aluguel é a obrigação gerada por uma visita válida. Exibir os três separadamente para que uma venda simbólica entre aliados não altere automaticamente o valor patrimonial da rua.

**Modelo inicial de teste.** Guardar dinheiro em centavos inteiros. Calcular cotação com preço de referência adaptado, melhoria no lote, índice de vizinhança e eventos ativos. Aplicar percentuais em pontos-base e arredondar ao centavo uma única vez no fim. Calcular todos os bairros a partir do mesmo estado anterior para impedir que a ordem de atualização altere preços.

Exemplo hipotético — referência de R$ 300 mil, obra de +10%, vizinhança de +5% e crise de −8%. Com percentuais somados sobre a base, a cotação é R$ 321 mil. O evento expira e a cotação volta a R$ 345 mil, se nada mais mudar. O jogador continua livre para pedir R$ 280 mil.

| Situação | Caminho proposto | Se ninguém aceitar |
|---|---|---|
| Aluguel devido | Aplicar isenção válida. Caso contrário, cobrar, reduzir, perdoar ou formalizar acordo. | Manter a obrigação original se não houve perdão ou alteração aceita. |
| Parcela vence | Conferir contrato, credor atual, valor e vencimento antes de debitar. | Abrir inadimplência se o caixa for insuficiente. |
| Venda de dívida | Transferir o direito de receber e preservar as condições do devedor. | O credor anterior conserva o direito. |
| Garantia | Identificar o bem e impedir promessa incompatível com outra garantia registrada. | O crédito só nasce com as condições aceitas. |
| Resgate | Publicar ofertas e verificar se o conjunto aprovado cobre a falta de caixa. | Esgotada a janela sem solução, declarar falência. |

~~~mermaid
flowchart TD
    A[Obrigação vencida] --> B{Isenta ou perdoada?}
    B -->|Sim| C[Encerrar cobrança]
    B -->|Não| D{Houve renegociação?}
    D -->|Sim| E[Registrar novos termos e quitar parte imediata]
    D -->|Não| F{Pode pagar?}
    F -->|Sim| G[Transferir ao credor]
    F -->|Não| H[Buscar crédito ou vender bens]
    H --> I{Recursos suficientes?}
    I -->|Sim| G
    I -->|Não| J[Receber ofertas de resgate]
    J --> K{Resgate aprovado cobre a falta?}
    K -->|Sim| G
    K -->|Não| L[Demolir obras e devolver títulos restantes ao banco]
    L --> M[Eliminar e avaliar vitória]
~~~

**Ponto crítico para decidir.** A execução de garantias pode conflitar com a devolução de bens ao banco. Sugestão para o teste — executar garantias válidas durante a inadimplência, antes da declaração de falência, abater o valor recuperado e devolver ao banco somente os bens restantes. Definir avaliação da garantia, excedente e ordem dos credores antes de programar. Não cobrar a mesma dívida duas vezes.

**Vitória.** Exibir na sala quais condições estão habilitadas e o significado de combiná-las. Para a primeira mesa, testar “a primeira condição satisfeita vence”. Calcular patrimônio líquido como caixa mais valor dos ativos e créditos recuperáveis menos dívidas, sem duplicar obras já incluídas nas cotações. Se o tempo acabar no meio de um negócio, concluir apenas operações já confirmadas e apurar o resultado. Ainda faltam critérios para empates, avaliação de créditos em atraso, sociedades e bairros compartilhados.

**Dados locais pendentes.** Selecionar oito bairros e três vias por bairro com fontes e datas. Guardar em cada registro nome, bairro, trecho, categoria, referência de preço, ajuste de balanceamento e fonte. Uma rua pode atravessar bairros. O exemplo da Rua das Figueiras não fixa a lista final. As quatro companhias precisam de tarifas e regras específicas. Não usar valores ilustrativos como pesquisa imobiliária.

## Conexão

**Dependência externa.** [Radmin VPN](https://www.radmin-vpn.com/) e [ZeroTier](https://docs.zerotier.com/start/) são alternativas para o grupo avaliar no Windows. O jogo deve aceitar uma interface IP compatível, sem exigir conta em um fornecedor específico nem redistribuir o programa de rede. A escolha do fornecedor continua aberta. O servidor do jogo roda no PC do anfitrião e a rede virtual tem suas próprias condições de uso.

~~~mermaid
flowchart TD
    A[Convidado desconectou] --> B[Pausar até 60 segundos]
    B --> C{Voltou?}
    C -->|Sim| D[Validar sessão e sincronizar visão privada]
    C -->|Não| E[Piloto conservador]
    E --> F{Cinco minutos desde a queda?}
    F -->|Não| G{Reconectou?}
    G -->|Sim| D
    G -->|Não| E
    F -->|Sim| H{Remoção aprovada?}
    H -->|Não ou sem votação| G
    H -->|Sim| I[Encerrar participação conforme regra da sala]
~~~

- Contar os cinco minutos desde a queda inicial. Pausar o relógio das intervenções durante a pausa coletiva e retomar com o tempo restante. Evitar que quedas repetidas reiniciem indefinidamente a mesma pausa.
- Piloto movimenta, paga obrigações possíveis e passa decisões opcionais. Não oferece, aceita, vende, compra, constrói nem escolhe resgates voluntários. **Em aberto** — insolvência durante ausência e destino dos bens após remoção. Remoção não equivale automaticamente a falência.
- Se apenas o cliente do anfitrião cair e o servidor continuar ativo, aplicar a regra de reconexão. Se a rede virtual cair, manter a sessão em memória enquanto o processo existir. Se o processo servidor fechar, o PC desligar ou o anfitrião encerrar a sala, a partida acaba para todos. Não há migração nem recuperação em disco na proposta inicial.
- Uma sessão ativa usa um identificador de retorno individual. O apelido não basta para reassumir o lugar. Guardar o estado apenas em memória e apagar os dados da sessão no encerramento. Preferências locais de vídeo e áudio são independentes da partida.

| Sintoma | Resposta esperada da interface |
|---|---|
| Lista vazia | Oferecer conexão direta e explicar onde o anfitrião copia o endereço. |
| Tempo de conexão excedido | Conferir rede virtual, autorização dos dispositivos, endereço, porta e regra específica do aplicativo no firewall. Não pedir para desativar o firewall. |
| Versões incompatíveis | Mostrar versão do cliente e versão necessária antes de ocupar a vaga. |
| Senha incorreta, sala lotada ou em andamento | Explicar a causa e distinguir nova entrada de reconexão. |
| Porta ocupada | Selecionar outra porta disponível e atualizar o endereço copiado. |
| Servidor encerrado | Informar que a sessão terminou e voltar ao menu. |

## Engenharia

**Escolhas confirmadas** — Windows, instalador, Godot 4, Rust, integração via godot-rust e GDScript tipado. **Propostas técnicas** — Tokio, servidor como processo filho, NSIS para o instalador, licença MIT para o código e modelos em GLB. Selecionar versões compatíveis e fixá-las após validar uma exportação mínima. A ponte nativa é um custo de manutenção que precisa ser medido.

~~~mermaid
flowchart TD
    A[Godot do anfitrião] --> B[Ponte Rust local]
    C[Godot de cada amigo] --> D[Ponte Rust do convidado]
    B -->|Conexão local| E[Servidor Rust no PC anfitrião]
    D -->|IP da rede virtual| E
    E --> F[Fila de comandos da sala]
    F --> G[Regras em Rust]
    G --> H[Estado em memória]
    H --> I[Visão pública e dados individuais]
    I --> B
    I --> D
~~~

O servidor controla dados, preços, posse, prazos e resultados. O cliente envia intenções. Toda operação tem identificador único, versão e autoria. Um comando repetido recebe o resultado anterior enquanto durar a sessão. Processar dinheiro e bens em conjunto. Uma falha não pode deixar apenas metade de uma troca concluída. A câmera e os efeitos visuais não determinam o resultado.

### Estrutura recomendada

| Caminho relativo ao futuro repositório | Responsabilidade |
|---|---|
| `Cargo.toml`, `Cargo.lock` | Workspace e dependências Rust fixadas. |
| `crates/domain/` | Identificadores, dinheiro, posse, relógio lógico e invariantes. Sem Godot e sem rede. |
| `crates/economy/` | Cotações, aluguel, banco e dívidas. |
| `crates/contracts/` | Oferta, versão, intervenção, autorização e execução. |
| `crates/gameplay/` | Turnos, cartas, detenção, falência, eventos e vitória. Coordena economia e contratos. |
| `crates/protocol/` | Comandos, respostas e visões públicas e privadas versionadas. |
| `crates/server/` | Sala, jogadores, temporizadores, rede e reconexão. |
| `crates/godot-bridge/` | Integração GDExtension e comunicação do cliente. Não recalcula resultados econômicos. |
| `client/` | Projeto Godot, cenas, câmera, personagens, tabuleiro, interface e recursos importados. |
| `data/` | Ruas, preços, eventos e cartas, com validação de referências e contagens. |
| `assets-source/` | Arquivos de criação, autoria e licenças. Não incluir fontes pesadas no instalador. |
| `tests/`, `scripts/`, `installer/` | Cenários de integração, automação de build e empacotamento Windows. |
| `docs/`, `memory/` | Especificações estáveis e estado operacional curto. |

**Sequência de entrega sugerida**

1. **Risco técnico.** Exportar uma cena Godot que carregue a extensão Rust, inicie o servidor local e mostre o endereço. Testar em Windows sem ferramentas de desenvolvimento.
2. **Primeira sessão real.** Dois PCs em redes diferentes, conectados pela mesma rede virtual. Entrar por endereço, validar senha, rolar os dados, sincronizar posição e reconectar.
3. **Primeira partida curta.** Três amigos, uma rua negociável e uma contraproposta nos segundos finais. Verificar se o momento é divertido antes de produzir toda a cidade.
4. **Economia e cidade.** Fechar pendências de garantias, prisão, cartas e vitória. Expandir para 40 casas e testar com seis pessoas. Construir um bairro visualmente completo antes de replicar a direção de arte.
5. **Distribuição.** Gerar instalador e desinstalador. Incluir cliente, biblioteca nativa, servidor, avisos de licença e guia de rede. Testar instalação limpa, atualização e encerramento sem processo órfão.

**Desempenho.** Meta inicial de 60 quadros por segundo, equivalente a cerca de 16,7 ms por quadro. Registrar máquina, resolução, qualidade e tempo dos quadros mais lentos. Medir chuva, luzes noturnas, seis personagens e abertura do painel. Usar instâncias para objetos repetidos, níveis de detalhe e efeitos ajustáveis. Rust não elimina gargalos de renderização.

## Memória

O arquivo operacional entregue junto com este documento pode iniciar `memory/CURRENT.md`. Ele registra o que existe, a próxima tarefa e os impedimentos. Não é salvamento de partida. O repositório permanece a fonte comum para ChatGPT, Gemini e Claude.

| Arquivo futuro | Quando consultar |
|---|---|
| `AGENTS.md` | Entrada comum. Manter instruções de leitura, comandos de validação e critérios de conclusão. |
| `CLAUDE.md` e `GEMINI.md` | Encaminhar para a entrada comum, sem duplicar as regras. |
| `memory/CURRENT.md` | A cada sessão. Limitar a cerca de 500 tokens. |
| `memory/INDEX.md` | Localizar módulo, testes e seção de design relevante. |
| `memory/modules/<tema>.md` | Somente o tema alterado. Registrar invariantes, dependências, riscos e testes. |
| `memory/DECISIONS.md` | Consultar a justificativa de decisões duráveis. Registrar data, escolha, motivo e decisão substituída. |
| `memory/archive/` | Histórico antigo, fora da leitura inicial. |

**Protocolo de trabalho.** Ler orientação, estado e índice. Abrir apenas o módulo da tarefa e a seção relevante do design. Verificar o código antes de confiar na memória. Fazer uma mudança pequena, executar testes pertinentes e registrar o resultado real. Ao terminar, substituir o resumo atual em vez de anexar conversas. Referenciar caminhos, não copiar código para os resumos. Não incluir senhas, endereços pessoais ou credenciais.

**Orçamento proposto.** Cerca de 800 tokens para orientações, 500 para estado, 500 para índice e 1.000 para o módulo. A soma de 2.800 é uma meta de contexto documental. Código, ferramentas e histórico da conversa variam por assistente.

## Testes

Cenários de aceitação a executar quando houver implementação. Não representam testes já aprovados.

| ID | Ação | Resultado esperado |
|---|---|---|
| T01 | Abrir com uma pessoa ou admitir uma sétima | Impedir início solo e recusar excesso de vagas. |
| T02 | Recusar uma rua livre | Manter no banco sem leilão. |
| T03 | Construir sem permissões e depois obter todas | Impedir a primeira operação. Permitir a segunda se houver caixa. |
| T04 | Vender a rua de quem autorizou, ou a de quem construiu | Encerrar a autorização e manter a obra que já existe. |
| T05 | Enviar proposta concorrente aos 9,9 s e outra aos 10,1 s | Pelo relógio do servidor, aceitar a primeira e rejeitar a tardia. |
| T06 | Repetir o mesmo aceite ou gastar o saldo antes da confirmação | Evitar duplicação. O negócio fecha, e o que faltar vira dívida (mudou em 26/12/2026). |
| T07 | Pagar a fiança de terceiro | Debitar o pagador uma vez e liberar o detido. |
| T08 | Acionar enchente durante a noite | Executar o efeito econômico uma vez. A iluminação não altera a conta. |
| T09 | Resgate cobre a obrigação ou falha | Manter solvente quem pagou. Em falência, devolver títulos remanescentes e demolir. |
| T10 | Entrar com descoberta indisponível | Conectar por endereço e porta na rede virtual. |
| T11 | Reconectar aos 40 s, aos 90 s ou após 5 min sem remoção | Restaurar o mesmo participante e sua visão privada sem nova vaga. |
| T12 | Consultar o estado recebido por um adversário | Não encontrar saldo, mão ou dívidas privadas de terceiros. |
| T13 | Fechar o servidor e abrir outra sala | Nenhuma partida anterior recuperável. |
| T14 | Executar em Windows sem Rust ou editor Godot | Abrir o jogo instalado e criar sala sem ferramentas de desenvolvimento. |

**Referências técnicas** — [Integração godot-rust](https://godot-rust.github.io/book/) · [Exportação Windows](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_windows.html) · [Licença Godot](https://godotengine.org/license/) · [Licenças do NSIS](https://nsis.sourceforge.io/License).

**Próxima validação recomendada** — confirmar em dois computadores que o anfitrião consegue abrir a partida sem terminal e que um amigo consegue entrar pelo endereço virtual. Depois incluir uma terceira pessoa para testar a disputa pública por uma rua.
