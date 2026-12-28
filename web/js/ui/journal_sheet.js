// "Jornal da Mesa": one line always on the table and, one tap away, the whole story of the match.

import { h } from "../dom.js";
import { icon } from "../icons.js";
import { openSheet } from "./modal.js";

const KINDS = [
  [/dice|moved/, "dice"], [/jail/, "jail"], [/attack/, "strike"], [/loan|debt|obligation|installment|foreclosed|estate/, "bank"],
  [/offer|deal|negotiation|window|sale|decision/, "trade"], [/building|permit/, "crane"], [/city|weather/, "city_event"], [/gift/, "gift"], [/card/, "cards"], [/property|purchase|rent|fare/, "home"],
];
const MOST_UNREAD = 99;

export function journalLines(items) {
  return h("ol", { class: "feed" }, items.map((item) => h("li", null, icon(KINDS.find(([kinds]) => kinds.test(item.kind))?.[1] || "history"), h("span", null, item.text))));
}

/** What the strip on the table shows: the last line and how many came since the last reading. */
export function tickerParts(store) {
  const [last] = store.feed;
  return [
    icon("megaphone", { solid: true }),
    h("span", { class: "ticker-line" }, last ? last.text : "Toque numa casa para ver a ficha dela."),
    store.unread ? h("b", { class: "ticker-count", "aria-label": `${store.unread} novidades` }, store.unread > MOST_UNREAD ? `${MOST_UNREAD}+` : store.unread) : null,
    icon("right"),
  ];
}

export function openJournal({ store, onRead }) {
  openSheet({
    title: "Jornal da Mesa",
    tone: "gold",
    live: () => {
      store.unread = 0;
      onRead();
      const [last, ...older] = store.feed;
      if (!last) return [h("p", { class: "lead" }, "A primeira edição sai na primeira jogada.")];
      const rounds = [...new Set(older.map((item) => item.round))];
      return [
        h("header", { class: "masthead" }, h("strong", null, "Santo André em Jogo"), h("small", null, `Edição da rodada ${store.view.round}`)),
        h("p", { class: "headline" }, last.text),
        rounds.map((round) => [h("h3", { class: "round-title" }, `Rodada ${round}`), journalLines(older.filter((item) => item.round === round))]),
      ];
    },
  });
}
