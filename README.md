# Santo André em Jogo

![Arte promocional de Santo André em Jogo: os seis personagens disputam a cidade](docs/design/capa-promocional.png)

<p align="center"><strong>Todo mundo quer ser dono da cidade.</strong></p>
<p align="center">2 a 8 jogadores · Windows, e celular em beta · Multiplayer entre amigos · Gratuito e open source</p>

<p align="center"><a href="https://github.com/tarcitani2/santo-andre-em-jogo/releases/latest"><strong>Baixar para Windows</strong></a> · <a href="#como-funciona">Como funciona</a> · <a href="#as-figuras-do-abc">Personagens</a> · <a href="#jogue-com-os-amigos">Como jogar</a></p>

**Imagine reunir os amigos para disputar quem vai dominar Santo André.** Comprar a Oliveira Lima, cobrar aluguel na Avenida Portugal, negociar uma rua da Figueiras e ver aquele amigo atravessar a negociação com uma oferta melhor.

Santo André em Jogo é um jogo digital de tabuleiro e negociação imobiliária, ambientado no ABC Paulista. A sorte ajuda, mas a capacidade de negociar, provocar, improvisar e fechar bons acordos é o que torna cada partida diferente.

## Como funciona

![Tabuleiro durante uma partida real em teste](docs/design/print-partida.png)

- **Compre, venda e negocie propriedades.** Forme grupos de ruas, cobre aluguéis, faça obras e administre seu patrimônio.
- **Interfira nas negociações.** As propostas são públicas: qualquer jogador pode cobrir uma oferta e disputar o negócio. O proprietário decide com quem fechar.
- **Faça alianças — ou desfaça todas elas.** Empréstimos, cartas, eventos e até a prisão criam oportunidades de ajudar ou atrapalhar os amigos.
- **Jogue do seu jeito.** O anfitrião pode configurar condições de vitória e duração da partida.

## "Espera aí, eu pago mais!"

![Um jogador reage ao ter sua oferta superada em uma disputa real](docs/design/print-disputa.png)

Uma oferta acaba de ser coberta. Você aceita a derrota ou aumenta o lance?

A graça do jogo está nessas situações. Negociações abertas, reações exageradas, deboche, provocações e reviravoltas transformam uma simples compra de imóvel em um espetáculo. A ideia é que até quem não está jogando naquele momento tenha motivo para prestar atenção.

## Santo André é o tabuleiro

São 40 casas, incluindo 24 ruas reais da cidade. O visual mistura tabuleiro tridimensional, ilustração de quadrinhos e cenários inspirados em lugares que os andreenses reconhecem de longe.

| Paranapiacaba | Paço Municipal | Shopping ABC |
| :---: | :---: | :---: |
| ![Relógio ferroviário de Paranapiacaba](docs/design/paranapiacaba.webp) | ![Paço Municipal de Santo André](docs/design/paco-municipal.webp) | ![Shopping ABC](docs/design/shopping-abc.webp) |

Da cobertura da Oliveira Lima ao relógio ferroviário de Paranapiacaba, a cidade aparece reinterpretada na linguagem artística do jogo: cores intensas, formas angulares e uma atmosfera urbana de quadrinhos.

![Menu principal do jogo com Paranapiacaba ao fundo](docs/design/print-menu.png)

## As figuras do ABC

Treze personagens fictícios, inspirados no cotidiano de Santo André. Cada um tem sua personalidade, suas provocações e um jeito próprio de reagir ao caos da partida.

| Personagem | Quem é |
| --- | --- |
| **Seu Valdir da Vólquis** | 35 anos de firma. Jura que tudo aqui era mato. |
| **Zé do Pastel** | O ambulante oficial do ABC. Sempre tem um negócio para oferecer. |
| **O Barão** | O aristocrata que está sempre um passo à frente. |
| **Doidinho do Centro** | O autoproclamado prefeito da Oliveira Lima. Conhece o dono de tudo. |
| **Rei do Rolê** | O playboy da Portugal. Seu pai faz o Pix. |
| **Madame da Figueiras** | Elegante, ambiciosa e pronta para comprar a rua inteira. |
| **Cadu do BCT** | O eterno quadrimestre. Calcula o aluguel por integral tripla e erra o troco. |
| **Seu Tonho da C.P.T.R.E.M.** | Maquinista veterano. Todo negócio atrasa por falha de sinalização. |
| **Dona Lurdes da Neblina** | A bruxa do cambuci. Negocia terreno na neblina de Paranapiacaba. |
| **Cleiton do Panfleto** | Ninguém cruza o calçadão sem levar sete cartõezinhos. |
| **Rô do Beco Diana** | A dona da madrugada. Sabe o segredo de todo mundo. |
| **Gilvão da Obra** | Corta fita até de tampa de bueiro e grava para o Reels. |
| **Biel do Liceuzão** | Resolve dívida ameaçando ligar para o pai. |

## Jogue com os amigos

![Sala multiplayer em uma sessão de teste com três jogadores](docs/design/print-sala.png)

Uma pessoa abre a sala, compartilha o endereço, e o restante da turma entra. É possível jogar em rede local ou pela internet com uma rede virtual compartilhada. Escolham seus personagens, acertem as condições da partida e comecem a disputa.

**No celular (beta):** quem abriu a sala no PC mostra um QR Code, e os amigos entram pelo navegador do iPhone ou do Android, sem instalar nada. Ainda está em teste.

**[Guia para jogar com amigos](docs/networking/guia-do-anfitriao.md)**

## Desenvolvimento e acesso

O jogo está em desenvolvimento ativo, na versão 0.7. As capturas acima foram registradas em uma sessão multiplayer de testes; a capa e os cenários são artes ilustrativas. A interface, as regras e os valores do jogo ainda podem mudar.

O projeto é gratuito, independente e de código aberto. O instalador não pede senha de administrador, e o jogo avisa e se atualiza sozinho quando sai versão nova. Como ele não tem assinatura digital, o Windows pode mostrar um aviso na primeira vez.

**[Baixe a versão mais recente](https://github.com/tarcitani2/santo-andre-em-jogo/releases/latest)** · **[Sugira melhorias ou reporte problemas](https://github.com/tarcitani2/santo-andre-em-jogo/issues)**

<details>
<summary>Para quem quer contribuir</summary>

Precisa de Windows 10 ou 11 e do Visual Studio (ou Build Tools) com **Desenvolvimento para desktop com C++**. O resto vai para a pasta `.tools`, sem alterar o sistema.

| Comando | Faz |
|---|---|
| `.\dev.cmd setup` | Baixa as ferramentas, na primeira vez |
| `.\dev.cmd client` | Abre o jogo |
| `.\dev.cmd multi 3` | Abre três janelas para jogar sozinho |
| `.\dev.cmd dev` | [Modo desenvolvedor](docs/development/modo-desenvolvedor.md): monta qualquer situação sem jogar |
| `.\dev.cmd check` | Tudo o que precisa passar antes de concluir |

`.\dev.cmd` sozinho lista todos.

- [Como contribuir](CONTRIBUTING.md)
- [Documento de design do jogo](docs/game-design/gdd.md)
- [Direção visual](docs/design/direcao-visual.md)
- [Arquitetura](docs/architecture/overview.md)
- [Estado do desenvolvimento](memory/CURRENT.md)

</details>

---

<p align="center"><strong>Feito para quem conhece Santo André e para quem vai conhecê-la jogando.</strong></p>
<p align="center">Projeto independente, sem vínculo com a Prefeitura de Santo André ou fabricantes de jogos de tabuleiro. Licença <a href="LICENSE">MIT</a>.</p>
