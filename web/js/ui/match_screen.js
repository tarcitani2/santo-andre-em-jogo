// The match. The shell is born once and each part has a place of its own that never moves: my
// card and the round on top, to look at; the board in the middle; and, under the thumb, what is
// urgent, the keys of the moment and the tabs. An update only rewrites what changed.

import { h, patch } from "../dom.js";
import { goalsList, goalsReminder } from "../goals_text.js";
import { icon } from "../icons.js";
import { trimMoney } from "../money.js";
import { BoardView } from "./board_view.js";
import { renderDealsTab } from "./deals_tab.js";
import { MobileDirector } from "./event_stage.js";
import { renderHandBankTab } from "./hand_bank_tab.js";
import { openJournal, tickerParts } from "./journal_sheet.js";
import { face, key, note } from "./kit.js";
import { openSheet, refreshModal } from "./modal.js";
import { renderPlayersFeedTab } from "./players_feed_tab.js";
import { openMyStreets, openPropertySheet } from "./property_sheet.js";
import { openResultModal } from "./result_modal.js";
import { openTradeBuilder } from "./trade_builder.js";
import { TurnBar } from "./turn_bar.js";
import { renderUrgentStack } from "./urgent_banner.js";

const TABS = [
  ["mesa", "dice", "Mesa"],
  ["hand", "cards", "Mão e banco"],
  ["deals", "trade", "Negócios"],
  ["players", "people", "Jogadores"],
];
/** Up to this many rivals there is room for the whole card of each one. */
const WIDE_RIVALS = 3;

export class MatchScreen {
  constructor({ store, orders, onLeave, onBackToLobby }) {
    this._store = store;
    this._orders = orders;
    this._onLeave = onLeave;
    this._onBackToLobby = onBackToLobby;
    /** Every way from one piece to another. */
    this._open = {
      tab: (tab) => this._setTab(tab),
      streets: () => openMyStreets({ store, open: this._open }),
      property: (space) => this._inspect(space),
      offer: (owner, propId) => openTradeBuilder({ store, orders, mode: "offer", targetOwner: owner, initialProperty: propId }),
      sale: (propId) => openTradeBuilder({ store, orders, mode: "sale", initialProperty: propId }),
      result: () => openResultModal({ store, onBackToLobby }),
    };
    this._board = new BoardView({ store, onSelectSpace: this._open.property });
    this._turnBar = new TurnBar({ store, orders, open: this._open });
    this._director = new MobileDirector({ store, board: this._board });
    this._build();
  }

  _build() {
    const part = (tag, cls, ...children) => h(tag, { class: cls }, children);
    this._topbar = part("header", "topbar");
    this._urgent = part("div", "urgent-stack");
    this._strip = part("div", "strip");
    this._ticker = h("button", { class: "ticker", type: "button", onClick: () => openJournal({ store: this._store, onRead: () => this._drawTicker() }) });
    this._mesa = part("div", "mesa", this._strip, this._board.tools, this._board.stage, this._ticker);
    this._pages = { hand: part("div", "page"), deals: part("div", "page"), players: part("div", "page") };
    this._tabbar = h("nav", { class: "tabbar", "aria-label": "Partes da partida" });
    this.element = part("div", "match",
      part("div", "top", this._topbar, this._director.delta),
      part("main", "match-body", this._mesa, Object.values(this._pages), this._director.element),
      this._urgent, this._turnBar.element, this._tabbar);
    // An open sheet stands on top of what is urgent, however tall it is.
    new ResizeObserver(([entry]) => {
      document.body.style.setProperty("--urgent-h", `${Math.ceil(entry.borderBoxSize[0].blockSize)}px`);
    }).observe(this._urgent);
  }

  update() {
    const store = this._store;
    if (!store.view) return;
    patch(this._topbar, this._topbarParts());
    const bars = renderUrgentStack({ store, orders: this._orders, onOpenDeals: () => this._setTab("deals") });
    patch(this._urgent, bars);
    document.body.classList.toggle("has-urgent", bars.length > 0);
    this._drawTabs();
    this._drawTab();
    this._turnBar.update();
    refreshModal();
    store.moods.wake();
  }

  /** What just happened, after `update`. */
  perform(events, before) {
    if (events.some((e) => e.event === "dice_rolled" || e.event === "fare_rolled")) this._board.roll();
    this._director.perform(events, before);
  }

  release() {
    this._turnBar.release();
  }

  reset() {
    this._director.clear();
    this._store.moods.preload();
  }

  /** Out of the match: every clock and every frame of it stops. */
  stop() {
    this._director.clear();
    this._board.stop();
    this._turnBar.stop();
  }

  _setTab(tab) {
    if (this._store.activeTab === tab) {
      this._pages[tab]?.scrollTo({ top: 0, behavior: "smooth" });
      return;
    }
    this._store.activeTab = tab;
    this._store.emit();
  }

  _inspect(spaceIdx) {
    const store = this._store;
    const mark = (space) => {
      store.selectedSpace = space;
      this._board.update();
    };
    openPropertySheet({
      store,
      orders: this._orders,
      spaceIdx,
      open: this._open,
      onClose: () => mark(null),
    });
    // After the sheet: the one that it replaced has just cleared the mark.
    mark(spaceIdx);
  }

  _drawTab() {
    const { activeTab } = this._store;
    const context = { store: this._store, orders: this._orders, open: this._open };
    this.element.dataset.tab = activeTab;
    this._mesa.hidden = activeTab !== "mesa";
    this._turnBar.element.hidden = activeTab !== "mesa";
    for (const [name, page] of Object.entries(this._pages)) page.hidden = name !== activeTab;
    if (activeTab === "mesa") {
      patch(this._strip, this._stripParts());
      this._drawTicker();
      this._board.update();
    } else if (activeTab === "hand") {
      patch(this._pages.hand, renderHandBankTab(context));
    } else if (activeTab === "deals") {
      patch(this._pages.deals, renderDealsTab(context));
    } else {
      patch(this._pages.players, renderPlayersFeedTab(context));
    }
  }

  _drawTicker() {
    patch(this._ticker, tickerParts(this._store));
  }

  _topbarParts() {
    const store = this._store;
    const { view, room } = store;
    const isMine = store.isMyTurn();
    const goal = room ? goalsReminder(room.goals) : "";
    return [
      h("div", { class: `my-card ${isMine ? "is-turn" : ""}` },
        face(store, store.me),
        h("div", { class: "my-money" },
          h("small", null, isMine ? h("b", { class: "ribbon" }, "Sua vez") : "Na carteira"),
          h("strong", { class: "cash" }, trimMoney(view.my_cash)),
          h("span", null, "Patrimônio ", h("b", null, trimMoney(view.my_net_worth))))),
      h("div", { class: "round-plate" },
        h("span", null, `Rodada ${view.round}`),
        (view.time_left_ms ?? null) === null ? null : store.matchClock(view.time_left_ms),
        goal ? h("small", null, goal) : null),
      h("button", { class: "square-key", type: "button", "aria-label": "Mais", onClick: () => this._menu() }, icon("gear", { solid: true })),
    ];
  }

  _stripParts() {
    const store = this._store;
    const rivals = store.rivals();
    this._strip.classList.toggle("strip--wide", rivals.length <= WIDE_RIVALS);
    return rivals.map((player) => {
      const isTurn = player.id === store.view.turn && !player.bankrupt;
      const trouble = player.bankrupt ? (player.removed ? "Saiu" : "Faliu") : store.isAway(player.id) ? "Caiu" : store.isJailed(player.id) ? "Preso" : "";
      const streets = store.propertiesOf(player.id).length;
      return h("button", { class: `seat ${isTurn ? "is-turn" : ""} ${player.bankrupt ? "is-out" : ""}`, type: "button", style: { "--owner": store.playerColor(player.id) }, onClick: () => this._setTab("players") },
        h("span", { class: "seat-face" }, face(store, player.id, "face--sm"),
          h("b", { class: "seat-initial" }, [...store.playerName(player.id)][0]?.toUpperCase()),
          player.cards ? h("b", { class: "seat-cards", "aria-label": `${player.cards} carta${player.cards === 1 ? "" : "s"} na mão` }, player.cards) : null),
        h("span", { class: "seat-text" }, h("b", null, store.playerName(player.id)), h("small", null, isTurn && !trouble ? "Jogando" : trouble || `${streets} título${streets === 1 ? "" : "s"}`)),
        trouble ? h("i", { class: "seat-sign" }, icon(trouble === "Preso" ? "jail" : "exit", { solid: true })) : null);
    });
  }

  _drawTabs() {
    const store = this._store;
    const badges = {
      mesa: store.activeTab !== "mesa" && store.isMyTurn() ? "!" : 0,
      hand: store.view.my_cards?.length || 0,
      deals: store.pendingDealsCount(),
      players: store.pendingVotesCount(),
    };
    patch(this._tabbar, TABS.map(([id, ico, label]) => {
      const isOn = store.activeTab === id;
      return h("button", { class: `tab ${isOn ? "is-on" : ""}`, type: "button", "aria-current": isOn ? "page" : null, onClick: () => this._setTab(id) },
        icon(ico, { solid: isOn }),
        h("span", null, label),
        badges[id] ? h("b", { class: `badge ${id === "hand" ? "badge--quiet" : ""}` }, badges[id]) : null);
    }));
  }

  _menu() {
    const { room } = this._store;
    openSheet({
      title: "Mais",
      body: [
        h("p", { class: "lead" }, h("strong", null, room?.name || "Sala"), `, ${room?.members?.length || 0} pessoas.`),
        room ? h("ul", { class: "goals" }, goalsList(room.goals).map(([ico, words]) => h("li", null, icon(ico, { solid: true }), words))) : null,
        note("Se a tela bloquear ou você trocar de app, seu lugar fica salvo."),
        key("Sair da partida", this._onLeave, { tone: "red", ico: "exit" }),
      ],
    });
  }
}
