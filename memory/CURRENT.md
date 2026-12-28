# Estado atual

**28/12/2026 · Santo André em Jogo · v0.7.2 publicada (protocolo 8) · celular em beta**

## O que foi feito

- **Celular (beta):** quem abre a sala no PC mostra um QR Code e os outros entram pelo navegador. Interface em `docs/design/interface-celular.md`; rede em `memory/modules/multiplayer.md`; pacote em `memory/modules/architecture.md`.
- **Segurança (0.7.1):** auditoria e correções em `memory/archive/2026-12-28-auditoria.md`; os limites de estranhos ficam em `door.rs` (D63).
- **Abrir sala (0.7.1):** escolhe a rede com internet e pode pedir o link na abertura (D64).
- **Link na hora (0.7.2):** ponto de encontro próprio em `ponto/`, na conta gratuita da pessoa (`docs/networking/ponto-de-encontro.md`, D65). Abre em menos de 1 s, com link fixo por PC; sem ele, o jogo cai no túnel.
- **Compatível da 0.6.0 em diante:** o protocolo não mudou. Segurança e link novo valem quando quem abre a sala tem a versão nova.
- **Testado:** `check` completo; jogo de verdade com dois celulares simulados pela internet, com queda e volta; o iPhone da pessoa entrou e jogou pelo protótipo do ponto. Não testado: Android, a 0.7.2 num iPhone e a lista de conferência.

## Fora do git

Trailer em `docs/trailer/` (não publicado). Cópia em `.claude/worktrees/agent-abc8e555efead8f3e`: só apagar com a pessoa.

## Próximos passos

1. Conferir que a conta da Cloudflare ficou mesmo com a pessoa: o endereço do ponto tem de abrir depois das 16:20 de 28/12/2026. Para publicar o ponto de novo, ela roda `npx wrangler@4.177.0 login` uma vez.
2. A pessoa valida no iPhone 14 com a lista de `docs/design/interface-celular.md`.
3. Retorno da turma; roda da provocação; aviso de versão nova no PC de um amigo.
