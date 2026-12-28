# Guia do anfitrião

Como abrir uma sala e trazer os amigos. Não é preciso usar o terminal.

## Quem está em casas diferentes

1. O grupo escolhe um programa de rede virtual, como Radmin VPN ou ZeroTier. O jogo não depende de nenhum deles e não os instala.
2. Todos entram na mesma rede virtual.
3. O anfitrião confere no programa qual é o próprio endereço nessa rede.

Quem está na mesma casa pula essa parte e usa a rede local.

## Abrir a sala

1. No menu, clique em **Abrir uma sala** e preencha seu nome.
2. Em **Rede dos seus amigos**, escolha o adaptador que eles também usam. Para a rede virtual, procure o nome do programa ou o endereço do passo 3.
3. Clique em **Abrir**. Na primeira vez, o Windows pergunta se o `santo-andre-server.exe` pode usar a rede. Permita só para as redes em que você joga.
4. Na sala, clique em **Copiar endereço** e envie aos amigos. Se a sala tiver senha, envie a senha também.
5. Em **Vence primeiro quem…**, escolha prazo, meta de patrimônio, bairros completos ou uma combinação. Mudou, todos confirmam de novo.
6. Quando todos marcarem **Estou pronto!**, clique em **Começar!**.

A sala existe enquanto o jogo do anfitrião estiver aberto. Não há salvamento.

## Entrar na sala

Clique em **Entrar numa sala**, preencha seu nome e cole o endereço que recebeu. Na mesma rede, **Procurar salas na rede** pode achar a sala sozinho; se não achar, use o endereço.

## Jogar pelo celular (iPhone e Android) — beta

O celular ainda está em teste. Se algo falhar, mande um print.

Não é preciso instalar aplicativo pela loja nem pagar licença. Quem está no celular entra pelo navegador na mesma sala que o PC.

1. O anfitrião abre a sala normalmente no Windows e clica em **Celular / QR Code** (ou em **Mais → Celular / QR Code** durante a partida).
2. **Na mesma Wi-Fi:** basta apontar a câmera do celular para o QR Code ou abrir o endereço `http://...` exibido na janela.
3. **Em casas diferentes (4G/5G ou outra Wi-Fi):** clique em **Gerar link da internet**. Na primeira vez, o jogo baixa o `cloudflared` oficial da Cloudflare (grátis, conferido por SHA-256) e gera um link `https://...trycloudflare.com` seguro sem precisar abrir porta no roteador. **Espere a janela dizer que o link está pronto:** costuma levar de 3 a 15 minutos, e até lá quem tentar vê "Não é possível acessar esse site". O QR Code muda sozinho.
4. No iPhone, abra o link no Safari e toque em **Compartilhar → Adicionar à Tela de Início** para jogar em tela cheia. Se bloquear a tela ou trocar de app, seu lugar fica salvo por até 60 s.
5. Recomenda-se colocar **senha na sala** ao gerar um link público pela internet. Ao fechar a sala ou o jogo, o link é desligado automaticamente.

## Se alguém não conseguir entrar

| Mensagem | O que conferir |
|---|---|
| Ninguém respondeu nesse endereço | Todos na mesma rede virtual, endereço e porta iguais aos copiados e permissão do `santo-andre-server.exe` no firewall do anfitrião. Não desative o firewall. |
| Versões diferentes do jogo | Todos precisam da mesma versão. Da 0.5.0 em diante o jogo avisa na tela inicial e se atualiza por um botão. |
| A partida já está no fim ou sem vaga | Dá para entrar no meio, enquanto houver vaga. Senão, espere a próxima. |

A senha da sala e as jogadas trafegam sem criptografia própria. A rede virtual costuma criptografar o caminho, a rede local de casa não. Não use na sala uma senha que você usa em outro lugar.
