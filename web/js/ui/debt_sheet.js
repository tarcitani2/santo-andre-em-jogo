// The overdue bill, seen by who owes, by who collects and by who only watches.

import { h } from "../dom.js";
import { formatMoney, shortMoney } from "../money.js";
import { openP2pLoanSheet } from "./hand_bank_tab.js";
import { face, field, head, key, moneyField, note, row, select } from "./kit.js";
import { closeModal, openSheet, showToast } from "./modal.js";
import { openTradeBuilder } from "./trade_builder.js";

export function openDebtSheet({ store, orders, open, askBankruptcy }) {
  // It leaves by itself when this debt is settled.
  const debtor = store.view.turn;
  const send = (act) => () => {
    closeModal();
    act();
  };
  openSheet({
    title: "Cobrança",
    tone: "debt",
    live: () => {
      const { phase, turn } = store.view;
      if (phase.kind !== "awaiting_payment" || turn !== debtor) return null;
      const { debt } = phase;
      const top = [
        h("div", { class: "debt-line" },
          face(store, turn), h("div", null, h("small", null, `${store.youOrName(turn)} deve`), h("strong", null, formatMoney(debt.amount)), h("small", null, `para ${store.toWhom(debt.creditor)}`)),
          (debt.creditor ?? null) === null ? null : face(store, debt.creditor)),
        (debt.property ?? null) === null ? null : row("Motivo", `visita em ${store.propertyShort(debt.property)}`),
      ];
      if (turn === store.me) return [...top, ...debtorSide(store, orders, open, debt, send, askBankruptcy)];
      if (debt.creditor === store.me) return [...top, ...creditorSide(store, orders, debt, send)];
      return [
        ...top,
        note(`Um resgate ainda salva: compre uma rua de ${store.playerName(turn)} ou empreste.`),
        key("Propor negócio", () => openTradeBuilder({ store, orders, mode: "offer", targetOwner: turn }), { ico: "trade" }),
        key("Oferecer empréstimo", () => openP2pLoanSheet({ store, orders, other: turn, role: "lend" }), { tone: "paper", ico: "bank" }),
      ];
    },
  });
}

function debtorSide(store, orders, open, debt, send, askBankruptcy) {
  const { view } = store;
  const missing = Math.max(0, debt.amount - view.my_cash);
  const bills = view.my_bills || [];
  const asked = debt.proposed_installments ?? null;
  const mayAsk = (debt.creditor ?? null) !== null && (debt.loan ?? null) === null;
  const longest = view.my_credit?.max_installments || 6;
  const parts = [row("Na carteira", formatMoney(view.my_cash)), row("Falta", formatMoney(missing), missing ? "is-bad" : "")];
  if (bills.length > 1) {
    parts.push(head(`Contas esperando (${bills.length})`, "doc", "debt"));
    for (const bill of bills) {
      parts.push(row(`Para ${store.nameOf(bill.creditor)}${(bill.property ?? null) === null ? "" : `, ${store.propertyShort(bill.property)}`}`, formatMoney(bill.amount)));
    }
  }
  parts.push(
    key(`Pagar ${shortMoney(debt.amount)}`, send(() => orders.pay()), { ico: "check", disabled: missing > 0 }),
    key("Pegar com o banco", send(() => open.tab("hand")), { tone: "paper", ico: "bank" }),
    key("Vender uma rua", () => open.streets(), { tone: "paper", ico: "home" }),
    key("Anunciar ou trocar", () => openTradeBuilder({ store, orders, mode: "sale" }), { tone: "paper", ico: "megaphone" })
  );
  if (mayAsk && asked === null) {
    let count = longest;
    parts.push(
      head("Parcelar sem juros", "history", "blue"),
      h("div", { class: "pair" },
        select(Array.from({ length: longest - 1 }, (_, i) => [i + 2, `${i + 2} vezes`]), longest, (value) => { count = Number(value); }),
        key("Pedir", send(() => orders.proposeInstallments(count)), { tone: "paper" }))
    );
  } else if (asked !== null) {
    parts.push(note(`Você pediu ${asked} parcelas. ${store.playerName(debt.creditor)} responde.`));
  }
  if (missing > 0) parts.push(key("Declarar falência", askBankruptcy, { tone: "red", ico: "rate_down" }));
  return parts;
}

function creditorSide(store, orders, debt, send) {
  const asked = debt.proposed_installments ?? null;
  const parts = [];
  if (asked !== null) {
    parts.push(
      note(`${store.playerName(store.view.turn)} pede ${asked} parcelas, sem juros.`),
      h("div", { class: "keys" },
        key("Recusar", send(() => orders.answerInstallments(false)), { tone: "paper", ico: "back" }),
        key("Aceitar", send(() => orders.answerInstallments(true)), { ico: "check" }))
    );
  }
  if ((debt.loan ?? null) !== null) parts.push(key("Tomar a garantia", send(() => orders.foreclose()), { tone: "red", ico: "key" }));
  parts.push(
    key("Perdoar um valor", () => openForgiveSheet(orders, debt.amount), { tone: "paper", ico: "gift" }),
    key("Perdoar tudo", send(() => orders.forgiveDebt(debt.amount)), { tone: "paper", ico: "gift" })
  );
  return parts;
}

function openForgiveSheet(orders, amount) {
  // Half of it, in whole cents.
  const money = moneyField(Math.trunc(amount / 2));
  openSheet({
    title: "Perdoar",
    subtitle: `A dívida é de ${formatMoney(amount)}.`,
    body: [
      field("Quanto perdoar", money.el),
      key("Perdoar", () => {
        const cents = money.get();
        if (!cents) {
          showToast("Digite um valor válido.");
          return;
        }
        orders.forgiveDebt(cents);
        closeModal();
      }, { ico: "gift" }),
    ],
  });
}
