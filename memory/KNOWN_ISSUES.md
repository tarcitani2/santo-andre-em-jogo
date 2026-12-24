# Problemas conhecidos

| ID | Problema | Efeito | Saída |
|---|---|---|---|
| K01 | Nunca testado em dois PCs nem em rede virtual | Firewall e adaptadores podem surpreender | Primeira tarefa de `memory/NEXT_TASKS.md` |
| K02 | Conexão sem criptografia própria | Na rede de casa, senha e jogadas podem ser lidas | Avisado no guia do anfitrião. Avaliar TLS na fase 13. |
| K03 | Executáveis sem assinatura digital | O SmartScreen pode alertar | Avaliar assinatura na fase 13 |
| K04 | Várias janelas abertas juntas disputam o cache de shaders | Godot registra `shader_gles3.cpp` e recompila | Inofensivo. `scripts/e2e.ps1` ignora só essa mensagem. |
| K05 | Workflow do GitHub nunca executado | Pode falhar na primeira vez | Conferir no primeiro push |
| K06 | Godot 4.7.2 cai ao sair da primeira importação se a extensão ainda não está na lista | 8 quedas em 24 importações limpas | Contornado em `scripts/lib/common.ps1` (0 em 44). Rever ao trocar o Godot. |
