// Waiting room: the seats, how to win and the key that matters, always under the thumb.

import { h } from "../dom.js";
import { goalsList } from "../goals_text.js";
import { icon } from "../icons.js";
import { buildCharacterGrid } from "./join_screen.js";
import { castFace, head, key } from "./kit.js";
import { closeModal, openSheet } from "./modal.js";

function seat(store, room, member, index) {
  if (!member) {
    return h("div", { class: "place place--empty" }, icon("person"), h("span", null, `Vaga ${index + 1}`));
  }
  const person = store.person(member.character);
  const isHost = member.id === room.host;
  const [state, tone, ico] = member.connected === false
    ? ["Caiu", "blue", "exit"]
    : isHost ? ["Anfitrião", "gold", "crown"] : member.ready ? ["Pronto", "green", "check"] : ["Aguardando", "wait", "history"];
  return h("div", { class: "place", style: { "--owner": person.color } },
    castFace(store, member.character, "face--stage"),
    h("strong", null, member.id === store.me ? `${member.name} (você)` : member.name),
    h("small", null, person.short),
    h("span", { class: `place-state place-state--${tone}` }, icon(ico, { solid: true }), state));
}

export function renderLobbyScreen({ store, orders, onLeave }) {
  const { room } = store;
  if (!room) return h("main", { class: "screen" });
  const members = room.members || [];
  const me = store.member(store.me);
  const amHost = store.isHost();
  const isReady = Boolean(me?.ready);
  const isFull = members.length >= 2 && members.every((m) => m.id === room.host || m.ready);
  const status = members.length < 2
    ? `Falta gente. Dá para jogar com 2 a ${room.max_players} pessoas.`
    : !isFull ? "Falta alguém marcar que está pronto." : amHost ? "Todo mundo pronto. É com você." : "Todo mundo pronto. O anfitrião começa.";

  const openPicker = () => openSheet({
    title: "Trocar personagem",
    body: buildCharacterGrid({
      store,
      selected: me?.character ?? 0,
      takenIds: new Set(members.filter((m) => m.id !== store.me).map((m) => m.character)),
      onSelect: (id) => {
        store.savePrefs({ character: id });
        orders.setCharacter(id);
        closeModal();
      },
    }),
  });

  return h(
    "main",
    { class: "screen screen--foot" },
    h("div", { class: "screen-head" },
      h("div", { class: "grow" }, h("h1", { class: "banner" }, room.name), h("p", null, `${members.length} de ${room.max_players} pessoas · ${room.has_password ? "com senha" : "sem senha"}`)),
      h("button", { class: "square-key", type: "button", "aria-label": "Sair da sala", onClick: onLeave }, icon("exit", { solid: true }))),
    h("div", { class: "places" }, Array.from({ length: room.max_players }, (_, index) => seat(store, room, members[index], index))),
    h("div", { class: "card" },
      head("Vence primeiro quem…", "crown", "green"),
      h("ul", { class: "goals" }, goalsList(room.goals).map(([ico, words]) => h("li", null, icon(ico, { solid: true }), words)))),
    h("div", { class: "thumb-bar" },
      h("p", { role: "status" }, status),
      h("div", { class: "keys" },
        key("Personagem", openPicker, { tone: "paper", ico: "mask" }),
        amHost
          ? key("Começar!", () => orders.startMatch(), { tone: "red", ico: "dice", cls: "key--main", disabled: !isFull })
          : key(isReady ? "Não estou pronto" : "Estou pronto!", () => orders.setReady(!isReady), { tone: isReady ? "paper" : "gold", ico: isReady ? "back" : "check", cls: "key--main" })))
  );
}
