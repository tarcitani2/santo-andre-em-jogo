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
- `Leave` e `Kick` trocam o `session_token` e tiram da partida na hora. Só quem cai sem avisar tem pausa.
- `hold_until` para o relógio enquanto a mesa vê o trem (16 s na chegada, 5 s na volta). Comando nesse tempo recebe `match_paused`.
- `decision_of` ignora parcelamento e desconto, senão quem deve renova os 3 min para sempre.
- Depois da pausa, o piloto joga. Falido em potencial ausente desiste só 5 min após a queda (provisório).
- Tempo com **ninguém** conectado não conta contra ninguém: foi a rede que caiu.
- Quem abriu a sala pelo jogo mantém o lugar mesmo no lobby. A sala dura enquanto o jogo dele estiver aberto. Só servidor avulso fecha após 10 min vazio.
- Servidor encerrado = partida perdida.
- `VoteSkip` só abre 3 min depois da última decisão (tempo de partida) e vale a maioria dos outros conectados. `RoomView.skip_vote` mostra quem votou. Entrar ou sair de `debt_deadline` zera a votação.
- Entrar com a partida andando: `Room::join_match` cria o jogador e avisa os outros com `PlayerJoined` antes de ele receber a partida inteira.
- A data do feriado vem do jogo do anfitrião (`ServerConfig::today`).
- Limites: 16 conexões, 16 KB por mensagem, 20 mensagens/s, 5 s para se apresentar, 15 s de silêncio.

A sala tem 2 a 8 lugares (`MAX_PLAYERS`). Cada lugar tem um personagem, único na sala: quem entra ganha o que pediu ou o primeiro livre; `SetCharacter` troca, e um ocupado responde `character_unavailable`.

Sala `dev` (`crates/server/src/room/dev.rs`): só em debug, só em `127.0.0.1`. Uma lista de passos vale inteira ou não vale. Lugar inventado não tem conexão nem ausência; por isso “conectado” é não ter `absent_since`.

## Falta

Sem criptografia própria (ver `memory/KNOWN_ISSUES.md`).
