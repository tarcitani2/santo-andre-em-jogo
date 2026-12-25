# Problemas conhecidos

| ID | Problema | Efeito | Saída |
|---|---|---|---|
| K01 | O firewall de quem abre a sala pode barrar os amigos sem o jogo avisar | Amigos não conseguem entrar | Visto no primeiro jogo real. Liberar `santo-andre-server.exe`; falta o jogo perceber e ensinar |
| K02 | Conexão sem criptografia própria | Na rede de casa, senha e jogadas podem ser lidas | Avisado no guia do anfitrião. Avaliar TLS na fase 13. |
| K03 | Executáveis sem assinatura digital | O SmartScreen pode alertar | Avaliar assinatura na fase 13 |
| K04 | Várias janelas abertas juntas disputam o cache de shaders | Godot registra `shader_gles3.cpp` e recompila | Inofensivo. `scripts/e2e.ps1` ignora só essa mensagem. |
| K05 | CI pronta mas não publicada: o login do `gh` não tem a permissão `workflow` | Nada valida os pushes | `gh auth refresh -h github.com -s workflow` e enviar o branch local `ci-workflow` |
| K06 | Godot 4.7.2 cai ao sair da primeira importação se a extensão ainda não está na lista | 8 quedas em 24 importações limpas | Contornado em `scripts/lib/common.ps1` (0 em 44). Rever ao trocar o Godot. |
| K07 | Dia, noite e clima (GDD 29 e 30) sumiram da tela junto com a cidade 3D | Evento municipal aparece só como texto e carta | A pessoa decide se volta, como efeito no tabuleiro ou no fundo |
| K09 | As pranchas e o desenho `barao.webp` trazem a marca “Banco Imobiliário”, registrada pela Estrela | Só no computador da pessoa (`.gitignore`); o jogo não as contém | Quem clonar não consegue rodar `docs/design/pranchas/limpar.py` nem refazer o palco do Barão |
| K11 | O lugar “Shopping ABC” mostra a marca real do shopping | Marca de terceiro num repositório público | Publicado na 0.3.0 com a pessoa avisada. Trocar a arte se o shopping reclamar |
| K13 | Fechar o jogo durante uma conexão sem resposta (até 5 s) pode dar erro na saída; visto no código, não reproduzido | A ponte é descarregada com a linha de rede ainda viva | Fazer `Connection` esperar a linha, como `Search` já faz |
| K12 | A logo e a abertura usam o brasão oficial de Santo André | Símbolo do município pode ter regra própria de uso | Publicado na 0.3.0 com a pessoa avisada. Conferir com a prefeitura |
| K14 | A Nova Limp é uma empresa real no tabuleiro | Nome de terceiro num jogo público | A pessoa disse em 25/12/2026 que os donos autorizaram. Trocar em `data/board/santo-andre.json` se mudarem de ideia |
| K15 | Os SZ Boys são amigos de verdade: rosto, nome e apelido num repositório público | Imagem de terceiros; o segredo também fica à vista no código | A pessoa disse em 25/12/2026 que todos autorizaram. As pranchas originais também estão no git, a pedido dela |
