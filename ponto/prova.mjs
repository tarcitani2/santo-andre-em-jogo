// Checks the rules of the meeting point against a running one. scripts/ponto.ps1 -Prova runs it.
// node prova.mjs ws://127.0.0.1:8787
import assert from "node:assert/strict";
import { createHash, randomBytes } from "node:crypto";

const base = process.argv[2];
const LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const codeOf = (secret) => Array.from(createHash("sha256").update(secret).digest().subarray(0, 12), (it) => LETTERS[it & 31]).join("");
const wait = (ms) => new Promise((done) => setTimeout(done, ms));

/** A connection that keeps what it hears. `refused` when it does not even open. */
async function open(path, headers = {}) {
  const socket = new WebSocket(base + path, { headers });
  const heard = [];
  const it = { socket, heard, send: (text) => socket.send(text) };
  socket.onmessage = ({ data }) => heard.push(data);
  const opened = new Promise((done) => {
    socket.onopen = () => done(true);
    socket.onerror = () => done(false);
  });
  it.hears = async (test, ms = 3000) => {
    for (const end = Date.now() + ms; Date.now() < end; await wait(10)) {
      const found = heard.findIndex(test);
      if (found >= 0) return heard.splice(found, 1)[0];
    }
    throw new Error("never heard it");
  };
  // Node waits for the line itself to end, which on this computer may never happen.
  it.ends = async (ms = 3000) => {
    for (const end = Date.now() + ms; Date.now() < end && socket.readyState === WebSocket.OPEN; await wait(10));
    return socket.readyState !== WebSocket.OPEN;
  };
  return (await opened) ? it : null;
}

const secret = randomBytes(16).toString("hex");
const code = codeOf(secret);
const asHost = (key = secret, at = code) => open(`/pc?s=${at}`, { "X-Chave": key });
const asPhone = (headers) => open(`/ws?s=${code}`, headers);

assert.equal(await asPhone(), null, "a room without a host is closed");
assert.equal(await open("/ws?s=curto"), null, "a code out of shape");
assert.equal(await asHost(randomBytes(16).toString("hex")), null, "somebody else's room");
assert.equal(await open(`/pc?s=${code}`), null, "a host without the secret");
assert.equal(await open(`/pc?s=${code}`, { "X-Chave": secret, Origin: "https://outro.example" }), null, "a page that pretends to be a host");

let host = await asHost();
assert.ok(host, "the host gets in");
assert.equal(await asPhone({ Origin: "https://outro.example" }), null, "another site");

const [ana, bia] = [await asPhone(), await asPhone()];
const [anaId, biaId] = [(await host.hears((it) => it[0] === "o")).slice(1, 9), (await host.hears((it) => it[0] === "o")).slice(1, 9)];
assert.notEqual(anaId, biaId);
ana.send("oi");
assert.equal(await host.hears((it) => it[0] === "m"), `m${anaId} oi`);
host.send(`m${biaId} só para a Bia`);
assert.equal(await bia.hears(() => true), "só para a Bia");
assert.equal(ana.heard.length, 0, "nobody reads what is for somebody else");
ana.send('{"type":"ping"}');
assert.equal(await ana.hears(() => true), '{"type":"pong"}');
assert.equal(host.heard.length, 0, "the host does not hear about it");

ana.send("x".repeat(17 * 1024));
assert.ok(await ana.ends(), "too much at once");
await host.hears((it) => it === `c${anaId}`);
host.send(`c${biaId}`);
assert.ok(await bia.ends(), "the host may end a connection");

const crowd = [];
for (let count = 0; count < 16; count++) crowd.push(await asPhone());
assert.ok(crowd.every(Boolean));
assert.equal(await asPhone(), null, "the seventeenth phone");

const again = await asHost();
assert.ok(again, "the host comes back after a drop");
assert.ok(await host.ends(), "and the old connection ends");
assert.ok((await Promise.all(crowd.map((it) => it.ends()))).every(Boolean), "the phones start again");
host = again;

// One phone loses the network without a word, the other goes on saying that it is there.
const [mute, alive] = [await asPhone(), await asPhone()];
const beat = setInterval(() => alive.send('{"type":"ping"}'), 4000);
await wait(22_000);
host.send("?");
assert.ok(await mute.ends(), "a silent phone leaves");
assert.equal(alive.socket.readyState, WebSocket.OPEN, "a living one stays");
clearInterval(beat);

host.socket.close();
assert.ok(await alive.ends(), "without a host there is no room");
assert.equal(await asPhone(), null);
console.log("PONTO OK");
process.exit(0);
