# Visão da arquitetura

```mermaid
flowchart LR
    subgraph PC do anfitrião
        G1[Godot] --> B1[Ponte Rust]
        B1 -->|processo filho| S[Servidor]
        S --> R[Regras em Rust]
    end
    subgraph PC de cada amigo
        G2[Godot] --> B2[Ponte Rust]
    end
    B1 -->|TCP local| S
    B2 -->|TCP pela rede virtual| S
```

## Quem faz o quê

| Crate | Responsabilidade | Não pode |
|---|---|---|
| `domain` | Dinheiro, identificadores, relógio lógico, dados | Fazer I/O |
| `economy` | Livro-caixa, cotação, aluguel | Conhecer turnos |
| `contracts` | Ofertas, versões, janela, escolha | Mexer em saldo ou título |
| `gameplay` | Turnos, falência, execução de acordos, visões | Conhecer rede, Godot ou hora real |
| `protocol` | Mensagens, quadros, limites, versão | Fazer I/O |
| `server` | Sala, ausências, conexões, processo | Conhecer Godot |
| `net-client` | Conexão do jogador em segundo plano | Conhecer regras |
| `godot-bridge` | Sinais e métodos para o Godot, processo do servidor | Calcular resultado |

`scripts/check-architecture.ps1` recusa qualquer dependência fora dessa ordem.

## Caminho de um comando

1. O botão chama um método de `GameClient`, por exemplo `accept_offer`.
2. `net-client` numera o comando e envia.
3. O servidor confere tamanho, formato, ritmo e assento.
4. A sala reconhece repetição, resolve prazos vencidos e chama `Game::handle`.
5. A regra roda numa cópia. Se falhar, nada muda e só o autor recebe o motivo.
6. Se der certo, cada pessoa recebe os eventos públicos e a própria visão.
7. O Godot redesenha a partir da visão. A animação usa os eventos.

## Qualidade

- **Nomes**: arquivos e funções em `snake_case`, tipos em `PascalCase`, códigos de erro em `snake_case` estáveis.
- **Erros**: enums sem dados com código estável, criados por `error_codes!`. O cliente traduz o código.
- **Logs**: `tracing` com campos (`link`, `player`, `error`) na saída de erro. O jogo grava em `user://server.log`.
- **Testes**: unidade ao lado do código; cenários do GDD com o ID no nome (`t05_...`); um defeito corrigido ganha teste.
- **Versões**: SemVer em `Cargo.toml`. Protocolo tem número próprio.
- **Dependências**: `Cargo.lock` versionado e `--locked` em tudo. Dependência nova precisa de motivo, manutenção ativa e licença compatível com MIT.
