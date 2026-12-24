# Arquitetura
> Camadas, dependências entre crates, comandos e distribuição

- Arquivos: `Cargo.toml`, `scripts/`, `installer/`, `.github/workflows/`
- Testes: `scripts/check-architecture.ps1`, `scripts/check-docs.ps1`
- GDD: Engenharia

## Como funciona

`domain` ← `economy`, `contracts` ← `gameplay` ← `protocol` ← `server` e `net-client` ← `godot-bridge`. As regras não veem rede nem Godot. `net-client` e a ponte só conhecem `protocol`, que reexporta os tipos necessários.

O servidor é um processo filho do jogo do anfitrião. Configuração vai por uma linha JSON na entrada padrão (senha e token ficam fora da lista de processos). Quando a entrada fecha, ele encerra: não sobra processo órfão nem se o jogo travar.

Dados de `data/` são embutidos no servidor na compilação. O cliente recebe o tabuleiro pela rede.

## Cuidados

- `client/bin/` recebe a DLL e o servidor. Feche jogo e editor antes de `build`, senão a cópia falha.
- `dist` deixa binários release em `client/bin/`. Rode `build` para voltar ao debug.
- Tudo o que o setup instala fica em `.tools/`, com versões em `scripts/toolchain.json` e `rust-toolchain.toml`.
- `unsafe` só no módulo `entry` da ponte.
- Crate novo exige regra em `scripts/check-architecture.ps1`.
