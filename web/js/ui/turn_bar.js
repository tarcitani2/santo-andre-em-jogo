// The one place where something is asked of me: a message and at most two keys, over the tabs.
// Phone counterpart of hud/moment_bar.gd and of `Desk._choose_actions`.

import { h, patch } from "../dom.js";
import { icon } from "../icons.js";
import { formatMoney, shortMoney } from "../money.js";
import { openDebtSheet } from "./debt_sheet.js";
import { openDiscardSheet } from "./hand_bank_tab.js";
import { cardFace, face, key, streetPlate } from "./kit.js";
import { closeModal, confirmSheet, openSheet } from "./modal.js";

/** A key that has just changed its meaning does not listen yet. */
const QUIET_MS = 350;
/** A command without an answer gives the keys back after this long. */
const PATIENCE_MS = 5_000;

const DOING = {
  awaiting_roll: "vai lançar os dados",
  awaiting_purchase: "decide se compra",
  awaiting_fare: "vai jogar pela tarifa",
  awaiting_payment: "resolve uma dívida",
  awaiting_discard: "vai descartar uma carta",
  awaiting_end_turn: "vai encerrar o turno",
};

export class TurnBar {
  /** `open` has the ways out of the bar: `tab`, `property`, `result`. */
  constructor({ store, orders, open }) {
    this._store = store;
    this._orders = orders;
    this._open = open;
    this._plan = {};
    this._words = "";
    this._quietUntil = 0;
    this._patience = null;
    this._message = h("div", { class: "moment-message" });
    this._keys = ["main", "second"].map((slot) => h("button", { class: "key", type: "button", onClick: () => this._press(slot) }));
    this._keyRow = h("div", { class: "keys" }, this._keys);
    this.element = h("section", { class: "moment", "aria-label": "Jogada" }, this._message, this._keyRow);
  }

  update() {
    window.clearTimeout(this._patience);
    this._patience = null;
    this._plan = this._read();
    const { main, second } = this._plan;
    const words = `${main?.word}|${second?.word}`;
    if (words !== this._words) {
      this._words = words;
      this._quietUntil = performance.now() + QUIET_MS;
    }
    this._write();
  }

  stop() {
    window.clearTimeout(this._patience);
    this._patience = null;
  }

  /** The server refused: the keys are back, with the same meaning. */
  release() {
    if (this._patience === null) return;
    window.clearTimeout(this._patience);
    this._patience = null;
    this._write();
  }

  _press(slot) {
    const spec = this._plan[slot];
    if (!spec || spec.off || this._patience !== null || performance.now() < this._quietUntil) return;
    if (!spec.opens) {
      this._patience = window.setTimeout(() => this.release(), PATIENCE_MS);
      this._write();
    }
    spec.act();
  }

  _write() {
    const { tone = "paper", player = null, title, note, more, plate = null } = this._plan;
    this.element.className = `moment moment--${tone}`;
    patch(
      this._message,
      plate !== null ? streetPlate(this._store, plate, "plate--sm") : player !== null ? face(this._store, player, "face--sm") : null,
      h("div", { class: "grow" }, h("strong", null, title), note ? h("p", null, note) : null),
      more ? h("button", { class: "square-key", type: "button", "aria-label": more.word, onClick: () => this._plan.more?.act() }, icon(more.ico, { solid: true })) : null
    );
    const isWaiting = this._patience !== null;
    ["main", "second"].forEach((slot, index) => {
      const spec = this._plan[slot];
      const button = this._keys[index];
      button.hidden = !spec;
      if (!spec) return;
      button.className = `key key--${spec.tone || (slot === "main" ? "gold" : "paper")} ${slot === "main" ? "key--main" : ""}`;
      button.disabled = Boolean(spec.off) || isWaiting;
      const isBusy = isWaiting && slot === "main";
      patch(button, icon(isBusy ? "sync" : spec.ico, { solid: true }), h("span", { class: "key-word" }, isBusy ? "Aguarde" : spec.word));
    });
    this._keyRow.hidden = !this._plan.main && !this._plan.second;
  }

  _read() {
    const store = this._store;
    const { view, room } = store;
    const plan = this._choose(view, store.isMyTurn());
    if (room?.pause) {
      for (const slot of ["main", "second"]) if (plan[slot] && !plan[slot].opens) plan[slot].off = true;
    }
    return plan;
  }

  _choose(view, myTurn) {
    const store = this._store;
    const orders = this._orders;
    const { phase } = view;
    if (phase.kind === "finished") {
      return { tone: "gold", player: phase.winner, title: `${store.youOrName(phase.winner)} venceu a partida!`, main: { word: "Ver o pódio", ico: "crown", act: this._open.result, opens: true } };
    }
    if (store.playerState(store.me)?.bankrupt) {
      return { player: view.turn, title: "Você saiu do jogo", note: "Dá para ficar e assistir até o fim." };
    }
    if (phase.kind === "awaiting_payment" && !myTurn && phase.debt.creditor === store.me) return this._collect(phase.debt);
    if (!myTurn) return this._watch(view);

    const isOpenDispute = store.negotiationAt("window") !== null;
    const hold = isOpenDispute ? "Espere a disputa acabar." : "";
    switch (phase.kind) {
      case "awaiting_roll":
        return store.isJailed(store.me) ? this._jail(view, isOpenDispute) : {
          tone: "gold", player: store.me, title: "Sua vez!", note: hold || "Lance os dados e ande pelo tabuleiro.",
          main: { word: "Lançar dados", ico: "dice", act: () => orders.roll(), off: isOpenDispute },
        };
      case "awaiting_fare": {
        const { property } = phase;
        return {
          tone: "gold", plate: property, title: "Jogue pela tarifa", note: hold || `Cada ponto dos dados custa ${shortMoney(store.propertyView(property).rent)}.`,
          main: { word: "Rolar a tarifa", ico: "dice", act: () => orders.roll(), off: isOpenDispute },
        };
      }
      case "awaiting_purchase": {
        const { property } = phase;
        const { quote, rent } = store.propertyView(property);
        const missing = quote - view.my_cash;
        return {
          tone: "gold", plate: property, title: formatMoney(quote),
          note: missing > 0 ? `Faltam ${shortMoney(missing)} para comprar.` : `${store.isCompany(property) ? "Tarifa por ponto" : "Aluguel"}: ${shortMoney(rent)}`,
          more: { word: "Ver a ficha da rua", ico: "doc", act: () => this._open.property(store.propertySpaceIndex(property)) },
          main: { word: "Comprar", ico: "home", act: () => orders.buy(), off: missing > 0 },
          second: { word: "Deixar", ico: "bank", act: () => orders.decline() },
        };
      }
      case "awaiting_payment":
        return this._owe(phase.debt, view);
      case "awaiting_discard":
        return {
          tone: "red", player: store.me, title: "Mão cheia", note: "Sua mão passou do limite. Escolha uma carta para devolver.",
          main: { word: "Escolher descarte", ico: "cards", act: () => openDiscardSheet({ store: this._store, orders }), opens: true },
        };
      case "awaiting_end_turn": {
        const here = store.propertyAtSpace(store.playerState(store.me).position);
        const mayBuild = here !== null && store.propertyView(here).build_options?.length > 0;
        return {
          tone: "gold", player: store.me, title: "Tudo resolvido?", note: "Antes de passar, dá para negociar, construir e usar cartas.",
          main: { word: "Encerrar turno", ico: "check", act: () => orders.endTurn() },
          second: mayBuild ? { word: "Construir", ico: "crane", act: () => this._open.property(store.propertySpaceIndex(here)), opens: true } : null,
        };
      }
      default:
        return { player: view.turn, title: "Sua vez" };
    }
  }

  _watch(view) {
    const store = this._store;
    const name = store.playerName(view.turn);
    const plan = { player: view.turn, title: `Vez de ${name}`, note: `${name} ${DOING[view.phase.kind] || "está jogando"}.` };
    const vote = store.room?.skip_vote;
    if (vote && vote.player !== store.me) {
      const voted = vote.voted || [];
      const isIn = voted.includes(store.me);
      plan.title = `${store.playerName(vote.player)} está demorando`;
      plan.note = `Para pular a vez: ${voted.length} de ${vote.needed} votos.`;
      plan.main = isIn
        ? { word: "Deixa pensar", ico: "back", tone: "paper", act: () => this._orders.voteSkip(false) }
        : { word: "Pular a vez", ico: "right", tone: "red", act: () => this._orders.voteSkip(true) };
    } else if (view.phase.kind === "awaiting_payment") {
      plan.note = `${name} deve ${shortMoney(view.phase.debt.amount)} para ${store.nameOf(view.phase.debt.creditor)}.`;
      plan.more = { word: "Ver a cobrança", ico: "doc", act: () => this._debt() };
    }
    return plan;
  }

  _jail(view, isOpenDispute) {
    const store = this._store;
    const habeas = (view.my_cards || []).find((c) => c.code === "habeas_corpus");
    const left = store.playerState(store.me).jailed;
    const bail = { word: `Fiança ${shortMoney(view.bail)}`, ico: "key", act: () => this._orders.payBail(store.me) };
    return {
      tone: "red", player: store.me, title: "Você está na prisão", note: `Tire uma dupla ou pague a fiança. ${left === 1 ? "Última tentativa." : `Restam ${left} tentativas.`}`,
      main: { word: "Tentar dupla", ico: "dice", act: () => this._orders.roll(), off: isOpenDispute },
      second: habeas ? { word: "Outras saídas", ico: "key", act: () => this._wayOut(habeas, bail), opens: true } : bail,
    };
  }

  _wayOut(habeas, bail) {
    const store = this._store;
    openSheet({
      title: "Sair da prisão",
      body: [
        cardFace(store, habeas.code),
        key("Usar habeas corpus", () => { closeModal(); this._orders.playCard(habeas.id, null, store.me); }, { ico: "key" }),
        key(bail.word, () => { closeModal(); bail.act(); }, { tone: "paper", ico: "bank" }),
      ],
    });
  }

  _owe(debt, view) {
    const missing = debt.amount - view.my_cash;
    const details = { word: "Ver a cobrança", ico: "doc", act: () => this._debt() };
    return {
      tone: "debt", player: debt.creditor ?? this._store.me, title: `Você deve ${formatMoney(debt.amount)}`,
      note: `Para ${this._store.nameOf(debt.creditor)}. ${missing > 0 ? `Faltam ${shortMoney(missing)}: venda, peça ou parcele.` : "Você tem como pagar."}`,
      more: details,
      main: missing > 0
        ? { word: "Resolver", ico: "bank", act: details.act, opens: true }
        : { word: "Pagar", ico: "check", act: () => this._orders.pay() },
      second: missing > 0 ? { word: "Falência", ico: "rate_down", tone: "red", act: () => askBankruptcy(this._orders), opens: true } : null,
    };
  }

  _collect(debt) {
    const store = this._store;
    const name = store.playerName(store.view.turn);
    const asked = debt.proposed_installments ?? null;
    const details = { word: "Ver a cobrança", ico: "doc", act: () => this._debt() };
    return {
      tone: "gold", player: store.view.turn, title: `${name} deve ${shortMoney(debt.amount)} a você`,
      note: asked === null ? "Espere, perdoe ou negocie." : `Pede para pagar em ${asked} parcelas, sem juros.`,
      more: details,
      main: asked === null
        ? { word: "Ver a cobrança", ico: "doc", act: details.act, opens: true }
        : { word: "Aceitar", ico: "check", act: () => this._orders.answerInstallments(true) },
      second: asked === null ? null : { word: "Não aceito", ico: "back", act: () => this._orders.answerInstallments(false) },
    };
  }

  _debt() {
    openDebtSheet({ store: this._store, orders: this._orders, open: this._open, askBankruptcy: () => askBankruptcy(this._orders) });
  }
}

function askBankruptcy(orders) {
  confirmSheet({
    title: "Declarar falência?",
    message: "Você sai da partida, e o banco vende tudo o que é seu para pagar as dívidas. Não tem volta.",
    confirmText: "Falir",
    danger: true,
    onConfirm: () => orders.goBankrupt(),
  });
}
