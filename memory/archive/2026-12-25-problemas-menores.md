# Problemas menores ou contornados

Tirados de `memory/KNOWN_ISSUES.md` em 25/12/2026. Continuam abertos.

| ID | Problema | Efeito | Saída |
|---|---|---|---|
| K04 | Várias janelas abertas juntas disputam o cache de shaders | Godot registra `shader_gles3.cpp` e recompila | Inofensivo. `scripts/e2e.ps1` ignora só essa mensagem. |
| K06 | Godot 4.7.2 cai ao sair da primeira importação se a extensão ainda não está na lista | 8 quedas em 24 importações limpas | Contornado em `scripts/lib/common.ps1` (0 em 44). Rever ao trocar o Godot. |
| K07 | Dia, noite e clima (GDD 29 e 30) sumiram da tela junto com a cidade 3D | Evento municipal aparece só como texto e carta | A pessoa decide se volta, como efeito no tabuleiro ou no fundo |
| K09 | As pranchas e o desenho `barao.webp` trazem a marca “Banco Imobiliário”, registrada pela Estrela | Só no computador da pessoa (`.gitignore`); o jogo não as contém | Quem clonar não consegue rodar `docs/design/pranchas/limpar.py` nem refazer o palco do Barão |
| K11 | O lugar “Shopping ABC” mostra a marca real do shopping | Marca de terceiro num repositório público | Publicado na 0.3.0 com a pessoa avisada. Trocar a arte se o shopping reclamar |
| K13 | Fechar o jogo durante uma conexão sem resposta (até 5 s) pode dar erro na saída; visto no código, não reproduzido | A ponte é descarregada com a linha de rede ainda viva | Fazer `Connection` esperar a linha, como `Search` já faz |
| K12 | A logo e a abertura usam o brasão oficial de Santo André | Símbolo do município pode ter regra própria de uso | Publicado na 0.3.0 com a pessoa avisada. Conferir com a prefeitura |
