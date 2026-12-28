// Hand (private cards), bank credit ("Nome na praça"), my loans and loans between friends.

import { h, prefersStillness } from "../dom.js";
import { icon } from "../icons.js";
import { formatBps, formatMoney, shortMoney } from "../money.js";
import { TIER_NAMES } from "../store.js";
import { cardFace, face, field, head, key, moneyField, note, row, section, select, tag } from "./kit.js";
import { closeModal, openSheet, showToast } from "./modal.js";

const DEFAULT_TERM = 3;
/** The catalog tells where the key is on the desk client. Here it is another place. */
const DEFENSE_WHEN = "Quando alguém jogar uma sabotagem. O botão aparece na faixa vermelha do alto.";

function times(count) {
  return `${count} parcela${count === 1 ? "" : "s"}`;
}

function openCardTargetSheet({ store, orders, card }) {
  const { kind } = store.validTargetsForCard(card.code);
  const play = (street, player) => {
    closeModal();
    orders.playCard(card.id, street, player);
  };
  openSheet({
    title: kind === "none" ? "Usar a carta" : "Em quem?",
    live: () => {
      if (!store.view.my_cards.some((c) => c.id === card.id)) return null;
      const off = !store.mayManage();
      const parts = [cardFace(store, card.code)];
      if (off) parts.push(note("Agora não dá: espere a sua vez."));
      if (kind === "none") return [...parts, key("Usar agora", () => play(null, null), { ico: "check", disabled: off })];
      const targets = store.validTargetsForCard(card.code).items;
      if (!targets.length) parts.push(note("Nenhum alvo serve para esta carta agora."));
      return parts.concat(targets.map((id) => {
        const isStreet = kind === "street";
        const owner = isStreet ? store.propertyView(id).owner : id;
        return h("button", { class: "line-key", type: "button", disabled: off, onClick: () => (isStreet ? play(id, null) : play(null, id)) },
          owner === null ? icon("home", { solid: true }) : face(store, owner, "face--sm"),
          h("span", { class: "grow" }, isStreet ? store.propertyShort(id) : store.youOrName(id), h("small", null, isStreet ? (owner === null ? "do banco" : store.youOrName(owner)) : store.isJailed(id) ? "na prisão" : `${store.playerState(id).cards} carta(s)`)),
          icon("right"));
      }));
    },
  });
}

/** One card too many: slide, pick one, which comes up, and only then confirm. */
export function openDiscardSheet({ store, orders, picked = null }) {
  const isOver = () => !(store.isMyTurn() && store.view.phase.kind === "awaiting_discard");
  if (isOver()) return;
  let chosen = picked;
  const confirm = key("Escolha uma carta", () => {
    closeModal();
    orders.discard(chosen);
  }, { tone: "red", ico: "undo", cls: "key--main", disabled: true });
  const cards = store.view.my_cards.map((card) => {
    const el = h("button", { class: "pick", type: "button", onClick: () => pick(card.id) }, cardFace(store, card.code));
    return { ...card, el };
  });
  const pick = (id) => {
    chosen = id;
    for (const card of cards) {
      const isOn = card.id === id;
      card.el.classList.toggle("is-on", isOn);
      card.el.setAttribute("aria-pressed", String(isOn));
      if (!isOn) continue;
      card.el.scrollIntoView({ behavior: prefersStillness() ? "auto" : "smooth", block: "nearest", inline: "center" });
      confirm.disabled = false;
      confirm.querySelector(".key-word").textContent = `Devolver ${store.cardInfo(card.code).title}`;
    }
  };
  openSheet({
    title: "Descarte uma",
    subtitle: "Deslize, toque na carta que volta para o baralho e confirme.",
    body: [h("div", { class: "hand hand--pick" }, cards.map((card) => card.el)), confirm],
    isOver,
  });
  if (chosen !== null) pick(chosen);
}

/** The key of a card says by itself why it cannot be used now. */
function cardKey(store, orders, card) {
  const { phase } = store.view;
  const info = store.cardInfo(card.code);
  if (store.isMyTurn() && phase.kind === "awaiting_discard") return key("Descartar", () => openDiscardSheet({ store, orders, picked: card.id }), { tone: "red", ico: "undo" });
  const say = (word) => key(word, null, { tone: "paper", disabled: true });
  if (info.defense_reaction) return say("Só como defesa");
  const targets = store.validTargetsForCard(card.code);
  if (targets.kind !== "none" && !targets.items.length) return say(card.code === "habeas_corpus" ? "Ninguém está preso" : "Nenhum alvo agora");
  if (!store.isMyTurn()) return say("Espere a sua vez");
  if (!store.mayManage()) return say("Resolva a jogada");
  return key(targets.kind === "none" ? "Usar agora" : "Escolher em quem", () => openCardTargetSheet({ store, orders, card }), { ico: "right" });
}

function openPayAheadSheet({ store, orders, loan }) {
  const counts = Array.from({ length: loan.remaining }, (_, i) => [i + 1, i + 1 === loan.remaining ? `Quitar tudo (${times(i + 1)})` : times(i + 1)]);
  const count = select(counts, 1);
  openSheet({
    title: "Adiantar parcelas",
    subtitle: `Você deve ${formatMoney(loan.balance)} para ${store.nameOf(loan.lender)}.`,
    body: [
      field("Quantas pagar agora", count),
      key("Pagar agora", () => {
        orders.payAhead(loan.id, Number(count.value));
        closeModal();
      }, { ico: "check" }),
    ],
  });
}

/** Ready offers fill the form. The bank also takes any other amount up to the limit. */
function openBankBorrowSheet({ store, orders }) {
  const credit = store.view.my_credit;
  const offers = credit.offers || [];
  const bill = h("p", { class: "sentence", "aria-live": "polite" });
  const say = () => {
    const [cents, count] = [money.get(), Number(term.value)];
    const offer = offers.find((o) => o.amount === cents && o.installments === count);
    bill.textContent = offer
      ? `${times(count)} de ${formatMoney(offer.installment)}. Devolve ${formatMoney(offer.installment * count)} no total.`
      : `Juros de ${formatBps(credit.rate_bps)} por parcela. O banco fecha a conta na hora.`;
  };
  const term = select(Array.from({ length: credit.max_installments }, (_, i) => [i + 1, times(i + 1)]), offers.at(-1)?.installments ?? DEFAULT_TERM, () => say());
  const money = moneyField(offers[0]?.amount ?? 0, () => say());
  const ready = [...new Set(offers.map((o) => o.amount))];
  say();
  openSheet({
    title: "Pegar com o banco",
    subtitle: `Até ${formatMoney(credit.limit)}.`,
    body: [
      ready.length ? h("div", { class: "money-keys" }, ready.map((sum) => h("button", { type: "button", class: "chip-key", onClick: () => money.put(sum) }, shortMoney(sum)))) : null,
      field("Quanto", money.el),
      field("Em quantas vezes", term),
      bill,
      key("Pegar empréstimo", () => {
        const cents = money.get();
        if (!cents) {
          showToast("Digite um valor válido.");
          return;
        }
        orders.borrow(cents, Number(term.value));
        closeModal();
      }, { ico: "bank" }),
    ],
  });
}

export function openP2pLoanSheet({ store, orders, other = null, role = "borrow" }) {
  const others = store.rivals().filter((p) => !p.bankrupt);
  if (others.length === 0) {
    showToast("Não sobrou ninguém para emprestar.");
    return;
  }
  const collateral = h("select", { class: "input" });
  const refresh = () => {
    const borrower = way.value === "borrow" ? store.me : Number(who.value);
    collateral.replaceChildren(
      h("option", { value: "" }, "Sem garantia"),
      ...store.propertiesOf(borrower).filter((id) => !store.propertyView(id).mortgaged).map((id) => h("option", { value: id }, store.propertyShort(id)))
    );
  };
  const way = select([["borrow", "Eu peço para"], ["lend", "Eu empresto para"]], role, () => refresh());
  const who = select(others.map((p) => [p.id, store.playerName(p.id)]), other ?? others[0].id, () => refresh());
  const principal = moneyField(0);
  const installment = moneyField(0);
  const longest = store.view.my_credit?.max_installments || 6;
  const term = select(Array.from({ length: longest }, (_, i) => [i + 1, times(i + 1)]), DEFAULT_TERM);
  refresh();
  openSheet({
    title: "Entre amigos",
    subtitle: "Se atrasar, quem emprestou pode ficar com a garantia.",
    body: [
      h("div", { class: "pair" }, way, who),
      field("Valor emprestado", principal.el),
      field("Em quantas vezes", term),
      field("Valor de cada parcela", installment.el),
      field("Garantia de quem pega (opcional)", collateral),
      key("Propor empréstimo", () => {
        const [sum, part] = [principal.get(), installment.get()];
        if (!sum || !part) {
          showToast("Informe o valor emprestado e o de cada parcela.");
          return;
        }
        const friend = Number(who.value);
        const [lender, borrower] = way.value === "lend" ? [store.me, friend] : [friend, store.me];
        orders.proposeLoan(lender, borrower, sum, Number(term.value), part, collateral.value === "" ? null : Number(collateral.value));
        closeModal();
      }, { ico: "doc" }),
    ],
  });
}

function refusalText(credit) {
  if (credit.refusal === "too_many_loans") return "Pague o que já deve ao banco antes de pedir mais.";
  if (credit.refusal === "credit_too_soon") return `O banco só ouve você de novo na rodada ${credit.next_round}.`;
  return "Sem ruas livres que segurem a dívida, o banco não empresta.";
}

function bankCard({ store, orders, open }) {
  const credit = store.view.my_credit;
  const isJailed = store.isJailed(store.me);
  const name = Math.min(100, Math.max(0, credit.name));
  return h(
    "div",
    { class: "card" },
    head("Nome na praça", "medal", credit.tier === "bad" ? "red" : credit.tier === "regular" ? "gold" : "green", h("b", null, `${credit.name} de 100`)),
    h("div", { class: "gauge", role: "img", "aria-label": `Nome ${credit.name} de 100` }, h("i", { style: { transform: `scaleX(${name / 100})` } })),
    h("div", { class: "row row--between" },
      tag(TIER_NAMES[credit.tier] || "Regular", "ink"),
      (credit.next_name ?? null) === null ? null : h("small", null, `Próxima faixa com ${credit.next_name}`)),
    row("Dá para pegar agora", formatMoney(credit.limit), "fact--big"),
    row("Juros por parcela", formatBps(credit.rate_bps)),
    row("Suas ruas garantem", formatMoney(credit.power)),
    row("Dívida total", `${shortMoney(credit.owed)} de ${shortMoney(credit.ceiling)}`),
    row("Contratos com o banco", `${credit.open_loans} de ${credit.most_loans}`),
    credit.refusal ? note(refusalText(credit), "note--warn") : null,
    isJailed ? note("O banco não atende quem está preso.", "note--warn") : null,
    h("div", { class: "keys" },
      key("Pegar com o banco", () => openBankBorrowSheet({ store, orders }), { ico: "bank", cls: "key--wide", disabled: credit.limit <= 0 || isJailed }),
      key("Entre amigos", () => openP2pLoanSheet({ store, orders }), { tone: "paper", ico: "people" }),
      key("Minhas ruas", () => open.streets(), { tone: "paper", ico: "home" }))
  );
}

function loanCard({ store, orders }, loan) {
  const iOwe = loan.borrower === store.me;
  return h(
    "div",
    { class: "card", dataset: { loan: loan.id } },
    h("div", { class: "row row--between" }, h("strong", null, iOwe ? `Você deve para ${store.nameOf(loan.lender)}` : `${store.playerName(loan.borrower)} deve a você`), tag(formatMoney(loan.balance), iOwe ? "debt" : "green")),
    note(`${times(loan.remaining)} de ${formatMoney(loan.installment)}${(loan.collateral ?? null) === null ? "" : `. Garantia: ${store.propertyShort(loan.collateral)}`}`),
    iOwe ? key("Adiantar parcelas", () => openPayAheadSheet({ store, orders, loan }), { tone: "paper", ico: "check" }) : null
  );
}

export function renderHandBankTab({ store, orders, open }) {
  const cards = store.view.my_cards || [];
  const loans = store.view.my_loans || [];
  return [
    section("Suas cartas", cards.length),
    cards.length
      ? h("div", { class: "hand" }, cards.map((card) => {
          const info = store.cardInfo(card.code);
          return h("div", { class: "hand-card", dataset: { card: card.id } },
            cardFace(store, card.code, info.when ? h("small", null, h("b", null, "Quando: "), info.defense_reaction ? DEFENSE_WHEN : info.when) : null),
            cardKey(store, orders, card));
        }))
      : h("p", { class: "empty" }, "Mão vazia. As cartas que dá para guardar vêm para cá, e só você vê."),
    section("Banco"),
    bankCard({ store, orders, open }),
    loans.length ? section("Empréstimos", loans.length) : null,
    loans.map((loan) => loanCard({ store, orders }, loan)),
  ];
}
