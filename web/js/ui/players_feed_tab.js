// Everybody at the table, the votes, the city and the whole history. Never anybody's money.

import { h } from "../dom.js";
import { icon } from "../icons.js";
import { shortMoney } from "../money.js";
import { WEATHER_ICONS, WEATHER_LABELS } from "../store.js";
import { journalLines } from "./journal_sheet.js";
import { face, head, key, note, section, tag } from "./kit.js";

function votes({ store, orders }) {
  const blocks = [];
  const skip = store.room?.skip_vote;
  if (skip) {
    const voted = skip.voted || [];
    const isIn = voted.includes(store.me);
    blocks.push(h("div", { class: "card card--hot" },
      head(`Pular a vez de ${store.youOrName(skip.player)}?`, "history", "red"),
      note(`${voted.length} de ${skip.needed} votos.`),
      skip.player === store.me ? null : key(isIn ? "Retirar meu voto" : "Votar para pular", () => orders.voteSkip(!isIn), { tone: isIn ? "paper" : "red", ico: isIn ? "back" : "right" })));
  }
  for (const vote of store.room?.removal_votes || []) {
    if (vote.player === store.me) continue;
    blocks.push(h("div", { class: "card card--hot" },
      head(`Tirar ${store.playerName(vote.player)} da mesa?`, "exit", "red"),
      note(`Está ausente. ${vote.votes} de ${vote.needed} votos.`),
      h("div", { class: "keys" },
        key("Manter", () => orders.voteRemoval(vote.player, false), { tone: "paper" }),
        key("Remover", () => orders.voteRemoval(vote.player, true), { tone: "red" }))));
  }
  return blocks;
}

function playerCard({ store, orders }, player) {
  const isMe = player.id === store.me;
  const streets = store.propertiesOf(player.id);
  const isJailed = store.isJailed(player.id) && !player.bankrupt;
  const plural = (n, one, many) => `${n} ${n === 1 ? one : many}`;
  return h(
    "article",
    { class: `card player ${store.view.turn === player.id ? "is-turn" : ""} ${player.bankrupt ? "is-out" : ""}` },
    h("div", { class: "deal" },
      face(store, player.id),
      h("div", { class: "grow" },
        h("strong", null, isMe ? `${store.playerName(player.id)} (você)` : store.playerName(player.id)),
        h("small", null, player.bankrupt ? "Fora do jogo" : `Está em ${store.spaceName(player.position)}`),
        h("small", null, `${plural(streets.length, "título", "títulos")} · ${plural(player.neighborhoods, "bairro", "bairros")} · ${plural(player.cards, "carta", "cartas")}`)),
      isJailed && !isMe ? key(`Fiança ${shortMoney(store.view.bail)}`, () => orders.payBail(player.id), { tone: "paper", ico: "key" }) : null),
    h("div", { class: "row" },
      store.view.turn === player.id && !player.bankrupt ? tag("Na vez", "gold") : null,
      player.bankrupt ? tag(player.removed ? "Saiu" : "Faliu", "debt") : null,
      isJailed ? tag("Na prisão", "red") : null,
      player.next_rent_free ? tag("Próximo aluguel grátis", "green") : null,
      store.isAway(player.id) ? tag("Caiu", "blue") : null,
      streets.map((id) => h("i", { class: "swatch", title: store.propertyShort(id), style: { backgroundColor: store.neighborhoodOf(id)?.color || "#8fb9cc" } })))
  );
}

export function renderPlayersFeedTab({ store, orders }) {
  const { view } = store;
  const city = view.city || { weather: "clear", events: [] };
  const mine = view.players.filter((p) => p.id === store.me);
  return [
    votes({ store, orders }),
    section("Na mesa", view.players.length),
    [...mine, ...store.rivals()].map((player) => playerCard({ store, orders }, player)),
    section("Cidade"),
    h("div", { class: "card" },
      h("div", { class: "row" }, icon(WEATHER_ICONS[city.weather] || city.weather), h("strong", null, WEATHER_LABELS[city.weather] || "")),
      city.events?.length ? null : note("Nenhum evento valendo agora."),
      (city.events || []).map((ev) => {
        const info = store.cardInfo(ev.code);
        const place = store.matchStart.board.neighborhoods.find((n) => n.id === ev.neighborhood);
        return h("div", { class: "event" }, tag(ev.rounds_left === 1 ? "1 rodada" : `${ev.rounds_left} rodadas`, "blue"), h("strong", null, info.title), note(place ? `Só em ${place.name}. ${info.rule}` : info.rule));
      })),
    section("Histórico"),
    store.feed.length
      ? journalLines(store.feed)
      : h("p", { class: "empty" }, "A partida começou agora."),
  ];
}
