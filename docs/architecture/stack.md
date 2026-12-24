# Versões

Conferidas em 24/12/2026 nas fontes oficiais e validadas por compilação, exportação e partida ponta a ponta.

| Peça | Versão | Onde está fixada |
|---|---|---|
| Rust | 1.101.0, `x86_64-pc-windows-msvc` | `rust-toolchain.toml` |
| Godot | 4.7.2-stable | `scripts/toolchain.json` |
| godot-rust | 0.5.6 com `api-4-7` | `Cargo.toml` |
| Tokio, serde, tracing, getrandom | Ver arquivo | `Cargo.lock` |
| NSIS | 3.13 | `scripts/toolchain.json` |
| MSVC | 14.44 com Windows SDK 26100 | Visual Studio da máquina |

**Regra de compatibilidade.** A extensão roda em qualquer Godot igual ou mais novo que a API escolhida. Para subir o Godot, espere o godot-rust oferecer o recurso `api-4-x` correspondente ou mantenha o atual e rode `.\dev.cmd check`.

**Fora por enquanto.** Blender entra com o primeiro modelo definitivo (fase 8).

Fontes: [godot-rust](https://godot-rust.github.io/book/toolchain/compatibility.html) · [Godot](https://github.com/godotengine/godot/releases) · [Rust](https://static.rust-lang.org/dist/channel-rust-stable.toml) · [NSIS](https://nsis.sourceforge.io/Download)
