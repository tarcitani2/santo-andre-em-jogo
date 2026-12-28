// Everything that is open on the table: negotiations, public sales, permits and loans.

import { h } from "../dom.js";
import { formatMoney } from "../money.js";
import { face, key, note, section, tag } from "./kit.js";
import { openTradeBuilder } from "./trade_builder.js";

/** One proposal: who, about what, how much, and the keys of whoever may answer. */
function paper(store, { kind, tone, player, title, line, worth, extra = null, keys = [], id }) {
  const [first = "nada", ...more] = worth;
  return h(
    "article",
    { class: `card ${tone === "red" ? "card--hot" : ""}`, dataset: { id } },
    h("div", { class: "deal" },
      face(store, player),
      h("div", { class: "grow" }, h("div", { class: "row" }, tag(kind, tone), extra), h("strong", null, title), h("small", null, line))),
    h("p", { class: "worth" }, h("b", null, first), more.map((part) => h("span", null, `+ ${part}`))),
    keys.length ? h("div", { class: "keys" }, keys) : null
  );
}

function sides(store, terms, shown) {
  const extras = store.describeSide({ ...terms.receives, properties: [] }, shown);
  return { worth: store.describeSide(terms.gives, shown), extras: extras.length ? ` Leva também ${extras.join(", ")}.` : "" };
}

function negotiation(neg, store, orders) {
  const { stage } = neg;
  const isOwner = neg.owner === store.me;
  const iAmOut = store.playerState(store.me)?.bankrupt;
  const isMyAnswer = stage.stage === "open" && stage.awaiting === store.me;
  const isDeciding = stage.stage === "deciding";
  const clock = stage.stage === "window" ? store.matchClock(stage.remaining_ms, "seconds") : null;
  return neg.offers.map((offer, index) => {
    const { worth, extras } = sides(store, offer.terms, offer.shown);
    const isBuyer = offer.buyer === store.me;
    const keys = [];
    if (isMyAnswer) {
      keys.push(
        key("Recusar", () => orders.closeOffer(neg), { tone: "paper", ico: "back" }),
        key("Contrapor", () => openTradeBuilder({ store, orders, mode: "counter", negotiation: neg }), { tone: "paper", ico: "trade" }),
        key("Aceitar", () => orders.acceptOffer(neg), { ico: "check", cls: "key--wide" })
      );
    } else if (stage.stage === "open" && (isOwner || isBuyer) && !neg.firm) {
      keys.push(key("Retirar", () => orders.closeOffer(neg), { tone: "paper", ico: "undo" }));
    } else if (isDeciding && isOwner) {
      keys.push(key(`Fechar com ${store.playerName(offer.buyer)}`, () => orders.chooseOffer(neg, offer), { ico: "check" }));
    }
    const isLast = index === neg.offers.length - 1;
    if (isLast && stage.stage === "window" && !isOwner && !iAmOut) keys.push(key("Eu cubro!", () => openTradeBuilder({ store, orders, mode: "intervene", negotiation: neg }), { tone: "red", ico: "megaphone" }));
    if (isLast && isDeciding && isOwner) keys.push(key("Desistir e manter", () => orders.keepProperty(neg), { tone: "paper", ico: "key" }));
    const wait = isMyAnswer ? "Aceitar abre 20 segundos para os outros cobrirem." : stage.stage === "open" ? `Aguarda ${store.playerName(stage.awaiting)}.` : isDeciding ? `${store.youOrName(neg.owner)} escolhe com quem fechar.` : "";
    return paper(store, {
      id: `${neg.id}.${offer.id}.${offer.version}`,
      kind: stage.stage === "open" ? "Proposta" : isDeciding ? "Decisão final" : "Em disputa",
      tone: stage.stage === "open" ? "blue" : "red",
      player: offer.buyer,
      title: store.propertyNames(neg.subject),
      line: `${store.youOrName(offer.buyer)} para ${store.youOrName(neg.owner)}.${extras} ${wait}`,
      worth,
      extra: [index === 0 ? clock : null, neg.firm ? tag("Firme", "gold") : null],
      keys,
    });
  });
}

function sale(item, store, orders) {
  const isMine = item.owner === store.me;
  const { worth, extras } = sides(store, item.terms, item.shown);
  return paper(store, {
    id: item.id,
    kind: "Anúncio",
    tone: "gold",
    player: item.owner,
    title: store.propertyNames(item.terms.receives.properties),
    line: `${store.youOrName(item.owner)} vende.${extras}`,
    worth,
    keys: [isMine
      ? key("Retirar anúncio", () => orders.withdrawSale(item.id), { tone: "paper", ico: "undo" })
      : key("Aceitar o anúncio", () => orders.acceptSale(item.id), { ico: "check", disabled: store.negotiationAt("window") !== null })],
  });
}

function permit(req, store, orders) {
  const worth = store.describeSide({ cash: req.fee, passes: req.pass ? [req.pass] : [] });
  return paper(store, {
    id: req.id,
    kind: "Licença",
    tone: "green",
    player: req.from,
    title: store.propertyShort(req.property),
    line: `${store.youOrName(req.from)} quer construir ao lado de ${store.propertyShort(req.neighbor)}.`,
    worth: worth.length ? worth : ["de graça"],
    keys: store.propertyView(req.neighbor)?.owner !== store.me ? [] : [
      key("Negar", () => orders.answerPermit(req.id, false), { tone: "paper", ico: "back" }),
      key("Dar licença", () => orders.answerPermit(req.id, true), { ico: "check" }),
    ],
  });
}

function loan(item, store, orders) {
  const isParty = item.lender === store.me || item.borrower === store.me;
  return paper(store, {
    id: item.id,
    kind: "Empréstimo",
    tone: "boost",
    player: item.lender,
    title: `${store.youOrName(item.lender)} → ${store.youOrName(item.borrower)}`,
    line: `${item.installments}× de ${formatMoney(item.installment)}, ${formatMoney(item.installments * item.installment)} no total${(item.collateral ?? null) === null ? "." : `, com ${store.propertyShort(item.collateral)} em garantia.`}`,
    worth: [formatMoney(item.principal)],
    keys: item.by === store.me
      ? [key("Retirar", () => orders.withdrawLoan(item.id), { tone: "paper", ico: "undo" })]
      : isParty
        ? [key("Recusar", () => orders.answerLoan(item.id, false), { tone: "paper", ico: "back" }), key("Assinar", () => orders.answerLoan(item.id, true), { ico: "check" })]
        : [],
  });
}

export function renderDealsTab({ store, orders }) {
  const { view } = store;
  const urgency = (neg) => (neg.stage.stage === "window" ? 0 : neg.stage.stage === "deciding" ? 1 : neg.stage.awaiting === store.me ? 2 : 3);
  const groups = [
    ["Negociações", [...(view.negotiations || [])].sort((a, b) => urgency(a) - urgency(b)), negotiation],
    ["Anúncios", view.sales || [], sale],
    ["Licenças", view.permit_requests || [], permit],
    ["Empréstimos", view.loan_proposals || [], loan],
  ].filter(([, items]) => items.length);
  const isOut = store.playerState(store.me)?.bankrupt;
  const left = view.my_proposals_left ?? 0;
  return [
    isOut ? null : h("div", { class: "keys" },
      key("Propor", () => openTradeBuilder({ store, orders, mode: "offer" }), { ico: "trade" }),
      key("Anunciar", () => openTradeBuilder({ store, orders, mode: "sale" }), { tone: "paper", ico: "megaphone" })),
    isOut ? null : note(left === 1 ? "Resta 1 proposta até a vez mudar." : `Restam ${left} propostas até a vez mudar.`),
    groups.length ? null : h("p", { class: "empty" }, "Nada em aberto. Toque numa casa do tabuleiro para propor negócio pela rua de alguém ou anunciar a sua."),
    groups.map(([title, items, draw]) => [section(title, items.length), items.map((item) => draw(item, store, orders))]),
  ];
}
