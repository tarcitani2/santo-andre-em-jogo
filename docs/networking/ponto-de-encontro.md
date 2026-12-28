# Ponto de encontro dos celulares

Serviço pequeno, em `ponto/`, que liga o PC de quem abre a sala aos celulares de qualquer rede. Fica na conta gratuita da Cloudflare de quem mantém o projeto. Nenhum anfitrião precisa de conta.

## Como funciona

1. O jogo faz uma conexão de saída com `/pc` e apresenta a chave secreta daquele PC (`Preferences.meeting_key`).
2. O código da sala é um resumo dessa chave. Por isso o link de cada PC é sempre o mesmo, e ninguém ocupa a sala de outra pessoa sabendo só o link.
3. O celular abre `https://<endereço>/?s=CODIGO`, recebe a página e se conecta a `/ws`.
4. O jogo cria, para cada celular, uma conexão com o servidor local, com o IP real no cabeçalho `CF-Connecting-IP`. Senha, regras e limites de estranhos continuam no servidor do PC.

O serviço não guarda nada e não entende o jogo. As mensagens passam por ele cifradas até a Cloudflare, que tecnicamente poderia lê-las, como no túnel. Se ele não responder em 8 s, o jogo usa o túnel gratuito sozinho.

## Limites

| Limite | Valor |
|---|---|
| Celulares por sala | 16 conexões |
| Mensagem do celular | 16 KB |
| Batidas na porta por endereço | 120 por minuto |
| Plano gratuito (28/12/2026) | 100 mil pedidos por dia; 20 mensagens recebidas contam como 1; a página não conta |

Passou do limite do dia, o serviço para até 21h de Brasília (00h UTC) e o jogo cai no túnel. O plano gratuito não cobra excesso.

## Publicar

Precisa de Node e do acesso à conta. A página do celular vai junto, então **publique de novo sempre que `web/` mudar numa versão**.

```
scripts\ponto.ps1 -Prova   # confere as regras neste computador
npx wrangler@4.177.0 login # só na primeira vez, abre o navegador
scripts\ponto.ps1          # publica
```

O endereço fica em `MeetingPoint.HOME` (`client/scripts/net/meeting_point.gd`). Trocar o endereço exige versão nova do jogo. A credencial da conta fica na pasta do usuário do Windows e nunca entra no git.

Fontes: [preços](https://developers.cloudflare.com/durable-objects/platform/pricing/) · [limites](https://developers.cloudflare.com/workers/platform/limits/) · [página gratuita](https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/)
