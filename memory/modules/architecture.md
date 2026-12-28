# Arquitetura
> Camadas, dependências entre crates, comandos e distribuição

- Arquivos: `Cargo.toml`, `scripts/`, `installer/`, `crates/updater/`
- Testes: `scripts/check-architecture.ps1`, `scripts/check-docs.ps1`
- GDD: Engenharia

## Como funciona

`domain` ← `economy`, `contracts` ← `gameplay` ← `protocol` ← `server` e `net-client` ← `godot-bridge`. As regras não veem rede nem Godot. `net-client` e a ponte só conhecem `protocol`, que reexporta os tipos necessários.

O servidor é um processo filho do jogo do anfitrião. Configuração vai por uma linha JSON na entrada padrão (senha e token ficam fora da lista de processos). Quando a entrada fecha, ele encerra: não sobra processo órfão nem se o jogo travar.

**Atualização:** `dist` roda `check-web.ps1`, empacota `web/` em `santo-andre-web.pak` (`tools/pack_web.py`, que tira recuo e comentários de JS e CSS, formato plano `SAWEB001` compatível com o limite de 30 arquivos planos do atualizador da v0.6.0), corta cada arquivo em pedaços que se repetem entre versões (`tools/build_update.gd`) e gera `atualizacao.json` e um `.pedacos`, que vão na release com o instalador. `cloudflared.exe` fica fora do instalador (baixado sob demanda por `TunnelTool`). O jogo instalado compara, baixa só o que falta por `Range`, confere SHA-256 de cada pedaço e do arquivo inteiro e chama `santo-andre-atualizador.exe` (`crates/updater`), que troca os arquivos com o jogo fechado, desfaz se falhar e abre o jogo. Release sem esses dois arquivos deixa os jogadores sem aviso. Toda versão exige a entrada dela em `client/scripts/text/changelog.gd`, com o recado: `check-changelog.ps1` para o `check` e o `dist` sem isso. O que fica fora do pacote é uma lista escrita à mão em `client/export_presets.cfg`; `tools/check_package.gd` pede todas as imagens do elenco ao pacote pronto e barra o `dist` se faltar alguma (a 0.5.0 saiu sem a alegria do Zé).

Dados de `data/` são embutidos no servidor na compilação. O cliente recebe o tabuleiro pela rede.

## Cuidados

- `client/bin/` recebe a DLL e o servidor. Feche jogo e editor antes de `build`, senão a cópia falha.
- `dist` deixa binários release em `client/bin/`. Rode `build` para voltar ao debug.
- Tudo o que o setup instala fica em `.tools/`, com versões em `scripts/toolchain.json` e `rust-toolchain.toml`.
- `unsafe` só no módulo `entry` da ponte.
- Crate novo exige regra em `scripts/check-architecture.ps1`.
