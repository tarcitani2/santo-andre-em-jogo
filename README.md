# Santo André em jogo

Jogo de negociação imobiliária para 2 a 6 amigos, ambientado em Santo André. Gratuito, de código aberto, para Windows x64.

![Três pessoas disputando a mesma rua](docs/design/disputa.jpg)

> “Espera, eu pago mais!”

**Estado:** protótipo 0.2. Dá para abrir uma sala, escolher como se vence, entrar por endereço, andar, comprar ruas e disputá-las em público. Tabuleiro e preços são provisórios.

## Rodar a partir do código

Precisa de Windows 10 ou 11 e do Visual Studio (ou Build Tools) com **Desenvolvimento para desktop com C++**. O resto vai para a pasta `.tools`, sem alterar o sistema.

```powershell
.\dev.cmd setup
```

```powershell
.\dev.cmd client
```

| Comando | Faz |
|---|---|
| `.\dev.cmd multi 3` | Abre três janelas para jogar sozinho |
| `.\dev.cmd test` | Testes de regras, sala, rede e processo |
| `.\dev.cmd e2e` | Partida real entre processos separados |
| `.\dev.cmd check` | Tudo o que precisa passar antes de concluir |
| `.\dev.cmd art` | Redesenha fonte, ícone e sons |
| `.\dev.cmd dist` | Jogo otimizado e instalador em `dist\` |

`.\dev.cmd` sozinho lista todos.

## Jogar com amigos

Veja o [guia do anfitrião](docs/networking/guia-do-anfitriao.md).

## Conhecer o projeto

- [Documento de design](docs/game-design/gdd.md)
- [Identidade visual](docs/design/identidade-visual.md)
- [Arquitetura](docs/architecture/overview.md) e [versões](docs/architecture/stack.md)
- [Roadmap](memory/ROADMAP.md)
- [Como contribuir](CONTRIBUTING.md)

O desenvolvimento é feito por agentes de IA. Para continuar com qualquer um deles: “Leia o AGENTS.md e continue o desenvolvimento a partir da memória atual.”

Licença [MIT](LICENSE). Projeto independente, sem relação com fabricantes de jogos de tabuleiro.
