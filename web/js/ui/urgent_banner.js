// The drawer of what cannot wait, under the thumb and over any sheet, whatever the tab: sabotage,
// the 20 s dispute and the pause.

import { countdownSpan, h } from "../dom.js";
import { cardFace, face, key } from "./kit.js";
import { openSheet } from "./modal.js";
import { openTradeBuilder } from "./trade_builder.js";

export function renderUrgentStack({ store, orders, onOpenDeals }) {
  const { view, room } = store;
  const bars = [];
  const isOut = store.playerState(store.me)?.bankrupt;

  if (room?.pause) {
    bars.push(h("div", { class: "urgent urgent--pause" },
      h("p", null, h("strong", null, "Partida pausada"), `Esperando ${store.playerName(room.pause.waiting_for)} voltar.`),
      countdownSpan(store.roomAt + room.pause.remaining_ms, "seconds")));
  }

  if (view?.attack) {
    const { attack } = view;
    const target = (attack.target_property ?? null) !== null ? store.propertyShort(attack.target_property) : store.youOrName(attack.target_player);
    const defenses = store.defenseCardsInHand();
    bars.push(h("div", { class: "urgent urgent--attack", role: "alert" },
      face(store, attack.by, "face--sm"),
      h("p", null, h("strong", null, `${store.cardInfo(attack.code).title}!`), `${store.youOrName(attack.by)} contra ${target}.`),
      store.matchClock(attack.remaining_ms, "seconds"),
      h("div", { class: "keys" },
        key("Ver a carta", () => openSheet({ title: "Sabotagem", live: () => (store.view.attack ? [cardFace(store, store.view.attack.code)] : null) }), { tone: "paper", ico: "cards" }),
        defenses.map((card) => h("div", { dataset: { card: card.id } }, key(`Usar ${store.cardInfo(card.code).title}`, () => orders.useDefense(card.id), { tone: "green", ico: "shield" }))))));
  }

  const dispute = store.negotiationAt("window");
  if (dispute) {
    const highest = Math.max(...dispute.offers.map((offer) => offer.terms.gives.cash));
    const leader = dispute.offers.at(-1);
    const isOwner = dispute.owner === store.me;
    bars.push(h("div", { class: "urgent urgent--window", role: "alert", dataset: { deal: `${dispute.id}.${dispute.offers.map((o) => `${o.id}-${o.version}`).join(".")}` } },
      face(store, leader.buyer, "face--sm"),
      h("p", null, h("strong", null, isOwner ? "Alguém cobre?" : leader.buyer === store.me ? "Você está na frente" : "Alguém paga mais?"), `${store.propertyNames(dispute.subject)}: ${store.describeSide({ cash: highest })[0] || "troca"}`),
      store.matchClock(dispute.stage.remaining_ms, "seconds"),
      h("div", { class: "keys" },
        key("Ver propostas", onOpenDeals, { tone: "paper", ico: "doc" }),
        isOwner || isOut ? null : key(leader.buyer === store.me ? "Subir o lance" : "Eu cubro!", () => openTradeBuilder({ store, orders, mode: "intervene", negotiation: dispute }), { tone: "red", ico: "megaphone" }))));
  }
  return bars;
}
