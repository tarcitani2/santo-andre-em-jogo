# Multiplayer
> Protocolo, sala, conexão, reconexão, pausas e limites

- Arquivos: `crates/protocol/`, `crates/server/`, `crates/net-client/`
- Testes: `crates/server/tests/`, `crates/protocol/`
- GDD: Conexão

## Como funciona

TCP com quadros de tamanho `u32` + JSON (`net.rs`) e, quando `web_port` é configurado, HTTP/1.1 + WebSocket RFC 6455 em `/ws` (`web.rs`, `ws.rs`, sem novas dependências externas). `room/` decide sem fazer I/O e recebe o tempo como parâmetro; `net.rs` e `web.rs` só movem bytes e alimentam a mesma fila `Inbound` com `Outbox::Tcp` ou `Outbox::Ws`. Uma tarefa única processa a fila da sala.

Com `web_port`, o servidor também responde `GET/HEAD /api/health` e serve arquivos estáticos permitidos de `web_dir` (sem path traversal, com `canonicalize`, limite de 64 requisições HTTP, 12 por origem). O `announce` em `stdout` só inclui `web_address` quando a porta web está ativa. O host Godot (`GameClient` + `TunnelProcess`) pode abrir um túnel rápido `cloudflared` sob demanda apontando para `web_address`, sempre desligado ao fechar a sala ou no modo dev. O endereço leva de 3 a 11 minutos para existir (medido em 28/12/2026): `client/scripts/net/tunnel_watch.gd` pergunta `/api/health` pelo link a cada 5 s, e só então o QR Code muda. `TunnelWatch.begin()` é o único caminho para pedir o link: tenta o ponto de encontro (`meeting_point.gd` e `ponto/`, ver `docs/networking/ponto-de-encontro.md`), que abre em menos de 1 s, e só depois o túnel; baixa o programa se faltar, e `main.gd` o chama na abertura quando o anfitrião pediu. Sair da sala cancela tudo.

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
- `VoteSkip` só abre 3 min depois da última decisão (tempo de partida) e vale a maioria dos outros conectados. `RoomView.skip_vote` mostra quem votou.
- Entrar com a partida andando: `Room::join_match` cria o jogador e avisa os outros com `PlayerJoined` antes de ele receber a partida inteira.
- A data do feriado vem do jogo do anfitrião (`ServerConfig::today`).
- `door.rs` decide o que um estranho pode antes de falar com a sala: senhas erradas, volta de expulso, lugares abandonados (D63). Bloqueado nem tem a senha conferida, senão a resposta a confirmaria.
- A origem é o IP. Só se acredita em `CF-Connecting-IP` quando a conexão vem deste computador, onde roda o túnel. Nenhum IP vai para o log.
- Quem ainda não tem lugar ocupa a fila (`Queue`): 64 ao todo, 8 por origem. Quem senta sai dela.
- `/ws` recusa `Origin` diferente de `Host`. Recurso novo na página precisa caber em `page_policy` (`web.rs`).
- Limites: 16 KB por mensagem, 20 mensagens/s, 5 s para se apresentar, 15 s de silêncio.

A sala tem 2 a 8 lugares (`MAX_PLAYERS`). Cada lugar tem um personagem, único na sala: quem entra ganha o que pediu ou o primeiro livre; `SetCharacter` troca, e um ocupado responde `character_unavailable`.

Sala `dev` (`crates/server/src/room/dev.rs`): só em debug, só em `127.0.0.1`. Uma lista de passos vale inteira ou não vale. Lugar inventado não tem conexão nem ausência; por isso “conectado” é não ter `absent_since`.

## Falta

Sem criptografia própria (ver `memory/KNOWN_ISSUES.md`).
