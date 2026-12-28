# Estado atual

**28/12/2026 · Santo André em Jogo · v0.7.1 publicada (protocolo 8) · celular em beta**

## O que foi feito

- **Celular (beta):** quem abre a sala no PC mostra um QR Code e os outros entram pelo navegador. Interface em `docs/design/interface-celular.md`; rede em `memory/modules/multiplayer.md`; pacote em `memory/modules/architecture.md`.
- **Segurança (0.7.1):** auditoria e correções em `memory/archive/2026-12-28-auditoria.md`; os limites de estranhos ficam em `door.rs` (D63).
- **Abrir sala (0.7.1):** escolhe a rede com internet e pode pedir o link na abertura (D64).
- **Compatível com a 0.6.0 e a 0.7.0:** o protocolo não mudou. As proteções valem quando quem abre a sala tem a 0.7.1.
- **Testado:** `check` completo, ataques repetidos num servidor local e navegador contra o servidor real. Não testado: as proteções pelo túnel real, Android e a lista do iPhone.

## Fora do git

Trailer em `docs/trailer/` (não publicado). Cópia em `.claude/worktrees/agent-abc8e555efead8f3e`: só apagar com a pessoa.

## Próximos passos

1. **Endereço fixo para o celular.** A pessoa joga sempre de outra rede, então o link gratuito é o gargalo (K27). Falta ela escolher: domínio próprio com túnel nomeado, que a Cloudflare recomenda, ou outro serviço.
2. A pessoa valida no iPhone 14 com a lista de `docs/design/interface-celular.md`.
3. Retorno da turma; roda da provocação; aviso de versão nova no PC de um amigo.
