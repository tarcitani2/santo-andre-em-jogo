# Multiplayer
> Protocolo, sala, conexão, reconexão, pausas e limites

- Arquivos: `crates/protocol/`, `crates/server/`, `crates/net-client/`
- Testes: `crates/server/tests/`, `crates/protocol/`
- GDD: Conexão

## Como funciona

TCP com quadros de tamanho `u32` + JSON. `room/` decide sem fazer I/O e recebe o tempo como parâmetro; `net.rs` só move bytes. Uma tarefa única processa a fila da sala.

A cada mudança, cada pessoa recebe os eventos e sua visão completa (menos de 2 KB medidos). Assim o cliente não reconstrói estado.

## Invariantes

- Só o anfitrião muda as metas, no lobby, e isso desmarca o pronto de todos.
- `seq` cresce por assento. Repetido recebe a resposta anterior; antigo demais é recusado. Nunca executa duas vezes.
- Voltar exige o `session_token`. Apelido não basta. Conexão nova derruba a antiga.
- Queda pausa a mesa por até 60 s **no total por pessoa e partida**. O relógio das janelas para junto.
- Depois da pausa, o piloto joga. Falido em potencial ausente desiste só 5 min após a queda (provisório).
- Tempo com **ninguém** conectado não conta contra ninguém: foi a rede que caiu.
- Quem abriu a sala pelo jogo mantém o lugar mesmo no lobby. A sala dura enquanto o jogo dele estiver aberto. Só servidor avulso fecha após 10 min vazio.
- Servidor encerrado = partida perdida.
- Limites: 16 conexões, 16 KB por mensagem, 20 mensagens/s, 5 s para se apresentar, 15 s de silêncio.

## Falta

Descoberta automática de salas, votação de remoção após 5 min. Sem criptografia própria (ver `memory/KNOWN_ISSUES.md`).
