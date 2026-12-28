# Estado atual

**28/12/2026 · Santo André em Jogo · v0.7.0 publicada (protocolo 8) · celular em beta**

## O que foi feito

- **Celular (beta):** quem abre a sala no PC mostra um QR Code e os outros entram pelo navegador. Interface em `docs/design/interface-celular.md`; rede em `memory/modules/multiplayer.md`; pacote em `memory/modules/architecture.md`.
- **Link da internet:** a janela conta a espera e só troca o QR Code quando este PC consegue abrir o link (`TunnelWatch`). Medido: de 3 a 11 minutos.
- **Regra nova (D58):** toda interface é pensada para PC e celular na mesma tarefa.
- **Compatível com a 0.6.0:** protocolo e regras não mudaram.
- **Atualização conferida:** uma cópia da 0.5.3 virou 0.7.0 baixando 22 MB.
- **Testado:** `check` completo e navegador contra o servidor real. No iPhone, só se viu a página abrir pelo link da internet; a lista de conferência não foi feita. Em Android, nada.

## Fora do git

Trailer em `docs/trailer/` (não publicado). Cópia em `.claude/worktrees/agent-abc8e555efead8f3e`: só apagar com a pessoa.

## Próximos passos

1. **Auditoria geral de segurança e privacidade.** A pessoa publicou a 0.7.0 como beta e deixou a auditoria para depois.
2. A pessoa valida no iPhone 14 com a lista de `docs/design/interface-celular.md`.
3. Retorno da turma sobre a 0.7.0; roda da provocação; aviso de versão nova no PC de um amigo.
