# Problemas conhecidos

| ID | Problema | Efeito | Saída |
|---|---|---|---|
| K01 | Nunca testado em dois PCs nem em rede virtual | Firewall e adaptadores podem surpreender | Primeira tarefa de `memory/NEXT_TASKS.md` |
| K02 | Conexão sem criptografia própria | Na rede de casa, senha e jogadas podem ser lidas | Avisado no guia do anfitrião. Avaliar TLS na fase 13. |
| K03 | Executáveis sem assinatura digital | O SmartScreen pode alertar | Avaliar assinatura na fase 13 |
| K04 | Várias janelas abertas juntas disputam o cache de shaders | Godot registra `shader_gles3.cpp` e recompila | Inofensivo. `scripts/e2e.ps1` ignora só essa mensagem. |
| K05 | CI pronta mas não publicada: o login do `gh` não tem a permissão `workflow` | Nada valida os pushes | A pessoa roda `gh auth refresh -h github.com -s workflow`; depois enviar o branch local `ci-workflow` |
| K06 | Godot 4.7.2 cai ao sair da primeira importação se a extensão ainda não está na lista | 8 quedas em 24 importações limpas | Contornado em `scripts/lib/common.ps1` (0 em 44). Rever ao trocar o Godot. |
| K07 | Dia, noite e clima (GDD 29 e 30) sumiram da tela junto com a cidade 3D | Evento municipal aparece só como texto e carta | A pessoa decide se volta, como efeito no tabuleiro ou no fundo |
| K09 | As pranchas e o desenho `barao.webp` trazem a marca “Banco Imobiliário”, registrada pela Estrela | Não estão no GitHub, só no computador da pessoa (`.gitignore`). O jogo não as contém | Quem clonar não consegue rodar `docs/design/pranchas/limpar.py` nem refazer o palco do Barão |
| K10 | Personagens ficam borrados em 2560×1440: a arte tem de 150 a 230 pixels por rosto e a tela pede até 1100 | Menu de personagem, reações e resultado | Próxima etapa combinada: gerar cada pose sozinha em alta, ou vetorizar. Ampliar por filtro não cria detalhe |
| K11 | O lugar “Shopping ABC” mostra a marca real do shopping | Uso de marca de terceiro num repositório público | Publicado na 0.3.0 com a pessoa avisada. Trocar a arte se o shopping reclamar |
| K13 | Fechar o jogo enquanto ele ainda tenta conectar num endereço que não responde (até 5 s) pode dar erro na saída; visto no código, não reproduzido | A ponte é descarregada com a linha de rede ainda viva | Fazer `Connection` esperar a linha, como `Search` já faz |
| K12 | A logo e a abertura usam o brasão oficial de Santo André | Símbolo do município pode ter regra própria de uso | Publicado na 0.3.0 com a pessoa avisada. Conferir com a prefeitura |
