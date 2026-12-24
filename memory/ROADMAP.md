# Roadmap

Uma fase termina quando o critério é verificado, não quando o código existe. Demonstrações podem atravessar fases.

| Fase | Depende de | Pronta quando | Estado |
|---|---|---|---|
| 0 Fundação | — | `setup`, `check` e memória funcionam em máquina limpa | Passa em pasta limpa; falta outro PC |
| 1 Rust e Godot | 0 | Jogo exportado carrega a extensão e abre o servidor em Windows sem ferramentas (T14) | Falta outro PC |
| 2 Multiplayer | 1 | Dois PCs em redes diferentes entram por endereço, jogam e reconectam (T10, T11); descoberta de salas | Parcial, só nesta máquina |
| 3 Tabuleiro | 2 | 40 casas do GDD com prisão, imposto e feriado | Protótipo de 12 casas |
| 4 Propriedades | 3 | Compra, aluguel, companhias, obras e autorizações permanentes (T03, T04) | Compra e aluguel |
| 5 Contratos | 4 | Toda forma de acordo da decisão 05 executa inteira ou não executa | Compra e permuta com disputa |
| 6 Crédito e falência | 5 | Empréstimos, garantias, venda de dívida e resgate (T09) sem quebrar invariantes | Falência simples |
| 7 Cartas e eventos | 4 | Mão secreta, reação, sabotagem e clima; efeito aplicado uma vez (T07, T08) | — |
| 8 Cidade | 3 | Um bairro completo aprovado, depois os oito, com fontes e datas | Cidade genérica, dia e noite |
| 9 Personagens | 8 | Aparência modular, reações e humor sem revelar saldo exato | Seis prontos, com reações |
| 10 Interface | 5, 6, 7 | Pessoa nova joga uma partida sem ajuda externa | Identidade visual aplicada |
| 11 Balanceamento | 6, 7 | Simulações e mesas reais ficam entre 45 e 90 min | Simulador pronto |
| 12 Otimização | 8, 9 | 60 FPS medidos no notebook de referência com 6 pessoas e chuva | — |
| 13 Distribuição | 1 | Instalação, atualização e remoção limpas em outro PC | Instalador gerado |
| 14 Lançamento | todas | T01 a T14 aprovados e três partidas reais sem falha grave | — |

**Antes de investir na cidade:** três amigos disputam uma rua de verdade e dizem se a janela de 10 s é divertida.
