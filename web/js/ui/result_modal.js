// The poster of the end of the match: only now everybody sees what everybody was worth.

import { h } from "../dom.js";
import { formatMoney } from "../money.js";
import { FINISH_REASONS } from "../store.js";
import { face, key } from "./kit.js";
import { closeModal, openSheet } from "./modal.js";

export function openResultModal({ store, onBackToLobby }) {
  const { result } = store;
  if (!result) return;
  openSheet({
    title: "Fim de jogo",
    body: [
      h("div", { class: "poster", style: { backgroundColor: store.playerColor(result.winner) } },
        h("img", { src: store.playerPortrait(result.winner, "smug"), alt: "" }),
        h("div", { class: "poster-band" }, h("strong", null, `${store.youOrName(result.winner)} venceu!`), h("span", null, FINISH_REASONS[result.reason] || "Partida encerrada."))),
      h("ol", { class: "standings" }, (result.standings || []).map((row, index) =>
        h("li", { class: row.player === result.winner ? "is-first" : "" },
          h("b", null, `${index + 1}º`),
          face(store, row.player, "face--sm"),
          h("span", { class: "grow" }, store.youOrName(row.player), h("small", null, row.bankrupt ? "Saiu antes do fim" : `${row.streets} título${row.streets === 1 ? "" : "s"}`)),
          h("strong", null, formatMoney(row.net_worth))))),
      key("Voltar para a sala", () => { closeModal(); onBackToLobby(); }, { ico: "back" }),
    ],
  });
}
