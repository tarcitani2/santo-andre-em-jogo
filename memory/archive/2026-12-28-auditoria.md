# Auditoria de segurança da 0.7.0 (28/12/2026)

Feita lendo o código e atacando um servidor local. **Corrigidos no mesmo dia:** K20, K21, K22, K24 e K25, com testes em `door.rs` e `websocket.rs`; os mesmos ataques foram repetidos e pararam de funcionar. **Abertos:** K23 e K26. Resta: muitas origens juntas ainda podem encher a fila de entrada. A tabela descreve a 0.7.0.

Fora do teste: o túnel da Cloudflare, o Android e um iPhone real.

| ID | Problema | Efeito | Saída |
|---|---|---|---|
| K20 | Senha da sala sem limite de tentativas (auditoria de 28/12/2026) | Quem tem o link ou está na rede descobre uma senha curta em segundos | Usar senha longa. Falta limitar os erros por origem; pelo túnel todos chegam com o mesmo endereço |
| K21 | Quem não sabe a senha consegue ocupar as conexões do servidor, pela página ou pelo jogo | Ninguém novo entra nem volta enquanto isso dura | Prazo total para o pedido HTTP e limite próprio para quem ainda não se apresentou |
| K22 | Entrar e sair no meio da partida gasta os números dos lugares, e quem foi expulso pode voltar com outro nome | Sala dá “cheia” até a partida acabar | Só acontece com quem sabe a senha. Barrar o expulso e limitar entradas |
| K23 | A atualização confia só na conta do GitHub: sem assinatura, `main` sem proteção e duas contas com escrita | Conta invadida atinge o computador de todos | 2FA nas duas contas; assinar `atualizacao.json` |
| K24 | Endurecimento da web: sem CSP nem proteção contra moldura, `/ws` aceita qualquer origem e pings do WebSocket não contam no limite | Baixo: não há falha de injeção conhecida | Cabeçalhos em `web.rs`, conferir `Origin`, contar os pings |
| K25 | O `server.log` do anfitrião guarda o IP de quem conecta | Contraria a regra dos logs; fica só no PC dele e é trocado a cada sala | Tirar `peer` das mensagens de `net.rs` e `web.rs` |
| K26 | Oito commits antigos públicos levam e-mail pessoal de dois autores | Dado pessoal exposto | Só reescrevendo o histórico, com a pessoa decidindo |

Sem problema encontrado: saldo, mão e chave de sessão alheios (partida de 3 pessoas até a rodada 6), comandos de anfitrião, caminhos de arquivo, 651 mensagens malformadas, 52 dependências Rust na base OSV, chaves no histórico e metadados nas imagens.
