# Problemas conhecidos

| ID | Problema | Efeito | Saída |
|---|---|---|---|
| K01 | O firewall de quem abre a sala pode barrar os amigos sem o jogo avisar | Amigos não conseguem entrar | Visto no primeiro jogo real. Liberar `santo-andre-server.exe`; falta o jogo perceber e ensinar |
| K02 | Conexão sem criptografia própria | Na rede de casa, senha e jogadas podem ser lidas | Avisado no guia do anfitrião. Avaliar TLS na fase 13. |
| K03 | Executáveis sem assinatura digital | O SmartScreen pode alertar | Avaliar assinatura na fase 13 |
| K05 | CI pronta mas não publicada: o login do `gh` não tem a permissão `workflow` | Nada valida os pushes | `gh auth refresh -h github.com -s workflow` e enviar o branch local `ci-workflow` |
| K16 | A ferrovia CPTÊMI imita a CPTM, e “Faz o L” é piada política | Marca de terceiro e brincadeira que nem todo mundo aceita, num jogo público | Pedidos da pessoa. Trocar em `santo-andre.json` e `lines.gd` |
| K17 | A 0.4.0 e as anteriores não se atualizam sozinhas | Quem as tem instala a 0.5.0 à mão, uma vez | Da 0.5.0 em diante o jogo avisa |
| K14 | A Nova Limp é uma empresa real no tabuleiro | Nome de terceiro num jogo público | A pessoa disse em 25/12/2026 que os donos autorizaram. Trocar em `data/board/santo-andre.json` se mudarem de ideia |
| K15 | Os SZ Boys são amigos de verdade: rosto, nome e apelido num repositório público | Imagem de terceiros; o segredo também fica à vista no código | A pessoa disse em 25/12/2026 que todos autorizaram. As pranchas originais também estão no git, a pedido dela |

Menores ou contornados (K04, K06, K07, K09, K11, K12 e K13): `memory/archive/2026-12-25-problemas-menores.md`.
