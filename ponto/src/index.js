// Meeting point: joins the computer that hosts a room and the phones of the players. It knows
// nothing about the game, keeps nothing and never sees the password check, which is done by the
// server on the host's computer.
//
// Host  -> /pc?s=CODE, with the secret of that computer in X-Chave. CODE is a digest of it.
// Phone -> /ws?s=CODE
// Between the host and here, text frames: "o<id> <address>" a phone arrived, "m<id> <message>",
// "c<id>" that phone left or has to leave, "?" look for phones that went silent.

import { DurableObject } from "cloudflare:workers";

const LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const CODE = /^[A-HJ-NP-Z2-9]{12}$/;
const SECRET = /^[0-9a-f]{32}$/;
const MOST_PHONES = 16;
const PHONE_BYTES = 16 * 1024;
const HOST_BYTES = 256 * 1024 + 16;
const SILENCE_MS = 20_000;
const ID_LENGTH = 8;

const refuse = (status, text) => new Response(text, { status, headers: { "Cache-Control": "no-store" } });

/** The same count as in client/scripts/net/meeting_point.gd. */
async function codeOf(secret) {
  const digest = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(secret)));
  return Array.from(digest.subarray(0, 12), (byte) => LETTERS[byte & 31]).join("");
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const isHost = url.pathname === "/pc";
    if (!isHost && url.pathname !== "/ws") return env.ASSETS.fetch(request);

    const code = url.searchParams.get("s") ?? "";
    if (request.headers.get("Upgrade") !== "websocket" || !CODE.test(code)) return refuse(400, "Sala invalida.");
    const { success } = await env.KNOCKS.limit({ key: request.headers.get("CF-Connecting-IP") ?? "" });
    if (!success) return refuse(429, "Tentativas demais.");

    const origin = request.headers.get("Origin");
    if (isHost) {
      // No page may pretend to be a host, and nobody else knows the secret behind a code.
      const secret = request.headers.get("X-Chave") ?? "";
      if (origin || !SECRET.test(secret) || (await codeOf(secret)) !== code) return refuse(403, "Chave errada.");
    } else if (origin && origin !== url.origin) {
      return refuse(403, "Origem nao permitida.");
    }
    return env.ROOMS.get(env.ROOMS.idFromName(code)).fetch(request);
  },
};

export class Room extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    // Answered without waking the room up, so an idle table costs nothing.
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('{"type":"ping"}', '{"type":"pong"}'));
  }

  host() {
    return this.ctx.getWebSockets("host").find((it) => it.readyState === WebSocket.OPEN);
  }

  phones() {
    return this.ctx.getWebSockets("phone").filter((it) => it.readyState === WebSocket.OPEN);
  }

  async fetch(request) {
    const { 0: theirs, 1: mine } = new WebSocketPair();
    if (new URL(request.url).pathname === "/pc") {
      // The host lost the network and is back: the old connection is dead, whatever it seems.
      // The phones come back by themselves, each one to its own seat.
      for (const old of this.ctx.getWebSockets("host")) old.close(4000, "replaced");
      this.release();
      this.ctx.acceptWebSocket(mine, ["host"]);
      return new Response(null, { status: 101, webSocket: theirs });
    }
    const host = this.host();
    if (!host) return refuse(404, "Sala fechada.");
    if (this.phones().length >= MOST_PHONES) return refuse(503, "Sala cheia de conexoes.");
    const id = crypto.randomUUID().slice(0, ID_LENGTH);
    this.ctx.acceptWebSocket(mine, ["phone", id]);
    mine.serializeAttachment({ id, since: Date.now() });
    host.send(`o${id} ${request.headers.get("CF-Connecting-IP") ?? ""}`);
    return new Response(null, { status: 101, webSocket: theirs });
  }

  webSocketMessage(from, text) {
    const phone = from.deserializeAttachment();
    if (typeof text !== "string") return from.close(1003);
    if (phone) {
      if (text.length > PHONE_BYTES) return from.close(1009);
      return this.host()?.send(`m${phone.id} ${text}`);
    }
    // Whoever was replaced does not speak for the room any more.
    if (from.readyState !== WebSocket.OPEN) return;
    if (text.length > HOST_BYTES) return from.close(1009);
    if (text === "?") return this.dropSilent();
    const [target] = this.ctx.getWebSockets(text.slice(1, 1 + ID_LENGTH));
    if (!target || target.readyState !== WebSocket.OPEN) return;
    if (text[0] === "m") target.send(text.slice(2 + ID_LENGTH));
    else if (text[0] === "c") target.close(1000);
  }

  webSocketClose(from) {
    this.left(from);
    // The other side only needs an answer when it was the first to say goodbye.
    if (from.readyState !== WebSocket.CLOSED) from.close();
  }

  webSocketError(from) {
    this.left(from);
  }

  left(from) {
    const phone = from.deserializeAttachment();
    if (phone) this.host()?.send(`c${phone.id}`);
    else if (!this.host()) this.release();
  }

  release() {
    for (const phone of this.phones()) phone.close(1012);
  }

  /** A phone without network does not say goodbye. Its last "I am here" tells. */
  dropSilent() {
    const now = Date.now();
    for (const phone of this.phones()) {
      const { id, since } = phone.deserializeAttachment();
      const seen = this.ctx.getWebSocketAutoResponseTimestamp(phone)?.getTime() ?? since;
      if (now - seen > SILENCE_MS) {
        this.host()?.send(`c${id}`);
        phone.close(1001);
      }
    }
  }
}
