// Builds the terms of an offer, a counteroffer, a cover or a sale announcement.
//
// `Terms` are always written from the side of whoever ends up with the street: `gives` is what the
// buyer hands over and `receives` what the owner does, whoever is writing. In a sale I am the
// owner and nobody is the buyer yet; in a counteroffer I may be either of them.

import { h } from "../dom.js";
import { formatMoney, shortMoney } from "../money.js";
import { bundle, terms } from "../orders.js";
import { field, head, key, moneyField, note, select, tag } from "./kit.js";
import { closeModal, openSheet, showToast } from "./modal.js";

const HONOR = "Quem oferece tem que honrar: vale por uma rodada inteira e, se faltar dinheiro na hora de fechar, vira dívida.";
const TEXTS = {
  offer: ["Negociar", "Publicar proposta"],
  counter: ["Contraproposta", "Enviar contraproposta"],
  intervene: ["Eu cubro!", "Entrar na disputa"],
  sale: ["Anunciar venda", "Publicar anúncio"],
};
const MOST_VISITS = 10;
const MOST_SHARE = 50;
const BPS_PER_PERCENT = 100;

function tick(text, value, isOn, onChange, { isFixed = false, color = null } = {}) {
  return h(
    "label",
    { class: `tick ${isFixed ? "is-fixed" : ""}` },
    h("input", { type: "checkbox", checked: isOn, disabled: isFixed, onChange: (ev) => onChange(ev.target.checked) }),
    color ? h("i", { class: "swatch", style: { backgroundColor: color } }) : null,
    h("span", { class: "grow" }, text),
    value ? h("small", null, value) : null
  );
}

/**
 * One side of the deal. `holder` hands it over (`null`: whoever buys). `now` is what this side
 * already has in the current offer. With `lockStreets` the streets are the subject and stay.
 */
function sideEditor({ store, holder, now = {}, streets = [], lockStreets = false, cash = 0, onChange }) {
  const isMine = holder === store.me;
  const picked = { properties: new Set(streets), cards: new Set(now.cards || []), loans: new Set(now.loans || []) };
  const toggle = (set, id) => (isOn) => {
    if (isOn) set.add(id);
    else set.delete(id);
    onChange();
  };
  const money = moneyField(cash, () => onChange());

  const owned = holder === null
    ? store.view.properties.map((p, id) => (p.owner !== null && p.owner !== store.me ? id : null)).filter((id) => id !== null)
    : store.propertiesOf(holder);
  const listed = lockStreets ? [...picked.properties] : owned;
  const streetTicks = listed.map((id) => {
    const isPledged = store.propertyView(id).mortgaged;
    return tick(store.propertyShort(id), isPledged ? "em garantia" : shortMoney(store.propertyView(id).quote), picked.properties.has(id), toggle(picked.properties, id), {
      isFixed: lockStreets || isPledged,
      color: store.neighborhoodOf(id)?.color || "#8fb9cc",
    });
  });

  // Only I know my cards and credits, so only I may offer them. What the other side already
  // showed goes on as it was.
  const papers = [];
  if (isMine) {
    for (const c of store.view.my_cards || []) papers.push(tick(store.cardInfo(c.code).title, "carta", picked.cards.has(c.id), toggle(picked.cards, c.id)));
    for (const l of store.view.my_loans || []) {
      if (l.lender === store.me) papers.push(tick(`Crédito com ${store.playerName(l.borrower)}`, shortMoney(l.balance), picked.loans.has(l.id), toggle(picked.loans, l.id)));
    }
  }

  const rentable = owned.filter((id) => !store.isCompany(id)).map((id) => [id, store.propertyShort(id)]);
  const [pass] = now.passes || [];
  const [share] = now.shares || [];
  const passStreet = select([["", "Sem passe livre"], ...rentable], pass?.property ?? "", onChange);
  const visits = select(Array.from({ length: MOST_VISITS }, (_, i) => [i + 1, `${i + 1} visita${i ? "s" : ""}`]), pass?.visits ?? 2, onChange);
  const shareStreet = select([["", "Sem sociedade"], ...rentable], share?.property ?? "", onChange);
  const percents = [...new Set([5, 10, 15, 20, 25, 30, 40, MOST_SHARE, ...(share ? [share.bps / BPS_PER_PERCENT] : [])])].sort((a, b) => a - b);
  const percent = select(percents.map((n) => [n, `${n}% do aluguel`]), share ? share.bps / BPS_PER_PERCENT : 10, onChange);
  const hasExtras = papers.length > 0 || rentable.length > 0;

  const el = [
    field("Dinheiro", money.el),
    streetTicks.length && holder !== null ? h("div", { class: "ticks" }, streetTicks) : null,
    hasExtras
      ? h("details", { class: "extras", open: Boolean(pass || share || picked.cards.size || picked.loans.size) },
          h("summary", null, holder === null ? "Pedir também rua, passe ou sociedade" : isMine ? "Cartas, créditos, passe e sociedade" : "Passe livre e sociedade"),
          holder === null ? h("div", { class: "ticks" }, streetTicks) : null,
          papers.length ? h("div", { class: "ticks" }, papers) : null,
          rentable.length ? [h("div", { class: "pair" }, passStreet, visits), h("div", { class: "pair" }, shareStreet, percent)] : null)
      : null,
  ];

  /** `null` while the money makes no sense. */
  const build = () => {
    const cents = money.get();
    if (cents === null) return null;
    return bundle({
      cash: cents,
      properties: [...picked.properties],
      cards: [...picked.cards],
      loans: [...picked.loans],
      passes: passStreet.value === "" ? [] : [{ property: Number(passStreet.value), visits: Number(visits.value) }],
      shares: shareStreet.value === "" ? [] : [{ property: Number(shareStreet.value), bps: Number(percent.value) * BPS_PER_PERCENT }],
    });
  };
  return { el, build };
}

export function openTradeBuilder({ store, orders, mode = "offer", targetOwner = null, initialProperty = null, negotiation = null }) {
  const [title, submitText] = TEXTS[mode];
  const rivals = store.rivals().filter((p) => !p.bankrupt);
  const current = negotiation?.offers[0];
  const highest = Math.max(0, ...(negotiation?.offers || []).map((o) => o.terms.gives.cash));
  let owner = mode === "sale" ? store.me : negotiation ? negotiation.owner : targetOwner ?? rivals.find((p) => store.propertiesOf(p.id).length)?.id ?? null;
  const buyer = mode === "sale" ? null : mode === "counter" ? current.buyer : store.me;
  if (owner === null) {
    showToast("Ninguém tem rua ainda. Volte quando alguém comprar alguma coisa.");
    return;
  }

  const host = h("div", { class: "stack" });
  const sentence = h("p", { class: "sentence", "aria-live": "polite" });
  let gives = null;
  let receives = null;

  const whoGives = (player) => (player === store.me ? "Você entrega" : player === null ? "Quem comprar entrega" : `${store.playerName(player)} entrega`);
  const read = () => {
    const [g, r] = [gives?.build(), mode === "intervene" ? current.terms.receives : receives?.build()];
    return g && r ? terms(g, r) : null;
  };
  const say = () => {
    if (!gives || (!receives && mode !== "intervene")) return;
    const deal = read();
    sentence.textContent = deal
      ? `${whoGives(buyer)} ${store.describeSide(deal.gives, current?.shown).join(", ") || "nada"} e recebe ${store.describeSide(deal.receives, current?.shown).join(", ") || "nada"}.`
      : "Confira os valores digitados.";
  };
  const draw = () => {
    gives = null;
    receives = null;
    // As much of the quote as there is, to start the talk. Everything can be changed.
    const quote = initialProperty === null ? 0 : store.propertyView(initialProperty).quote;
    const opening = mode === "sale" ? quote : mode === "offer" ? Math.min(quote, store.view.my_cash) : mode === "counter" ? current.terms.gives.cash : highest;
    const left = sideEditor({
      store,
      holder: buyer,
      now: mode === "counter" ? current.terms.gives : {},
      streets: mode === "counter" ? current.terms.gives.properties : [],
      cash: opening,
      onChange: say,
    });
    const parts = [head(whoGives(buyer), "bag", "gold"), left.el];
    if (mode === "intervene") {
      parts.push(note(`O maior lance é ${formatMoney(highest)}. Para cobrir, tem que passar disso.`), head(whoGives(owner), "home", "blue"),
        h("div", { class: "row" }, store.describeSide(current.terms.receives, current.shown).map((part) => tag(part, "paper"))));
    } else {
      const isOffered = initialProperty !== null && store.propertyView(initialProperty).owner === owner;
      receives = sideEditor({
        store,
        holder: owner,
        now: mode === "counter" ? current.terms.receives : {},
        streets: mode === "counter" ? negotiation.subject : isOffered ? [initialProperty] : [],
        lockStreets: mode === "counter",
        cash: mode === "counter" ? current.terms.receives.cash : 0,
        onChange: say,
      });
      parts.push(head(whoGives(owner), "home", "blue"), receives.el);
    }
    gives = left;
    host.replaceChildren(...h("div", null, parts).childNodes);
    say();
  };

  const submit = () => {
    const deal = read();
    if (!deal) {
      showToast("Confira os valores digitados.");
      return;
    }
    const { cash: _cash, ...assets } = deal.receives;
    if (!Object.values(assets).some((list) => list.length)) {
      showToast(mode === "sale" ? "Marque o que você quer vender." : "Marque o que você quer receber.");
      return;
    }
    if ((mode === "offer" || mode === "sale") && store.view.my_proposals_left === 0) {
      showToast(store.messageOf("proposal_limit"));
      return;
    }
    if (mode === "intervene") {
      // Somebody may have covered while I was typing: what was typed stays, to try again.
      const live = store.negotiationAt("window");
      const most = live?.id === negotiation.id ? Math.max(...live.offers.map((o) => o.terms.gives.cash)) : null;
      const isOnlyCash = store.describeSide({ ...deal.gives, cash: 0 }).length === 0;
      if (most !== null && isOnlyCash && deal.gives.cash <= most) {
        showToast(`O maior lance é ${formatMoney(most)}. Tem que passar disso.`);
        return;
      }
    }
    if (mode === "offer") orders.publishOffer(owner, deal);
    else if (mode === "counter") orders.counterOffer(negotiation, deal);
    else if (mode === "intervene") orders.intervene(negotiation, deal);
    else orders.publishSale(deal);
    closeModal();
  };

  draw();
  openSheet({
    title,
    subtitle: mode === "sale" ? "Quando alguém aceitar, os outros têm 20 segundos para cobrir." : "",
    body: [
      mode === "offer" && rivals.length > 1
        ? field("Negociar com", select(rivals.map((p) => [p.id, `${store.playerName(p.id)} · ${store.propertiesOf(p.id).length} título(s)`]), owner, (value) => { owner = Number(value); draw(); }))
        : null,
      host,
      h("div", { class: "sheet-foot" }, sentence, key(submitText, submit, { tone: mode === "intervene" ? "red" : "gold", ico: "megaphone" })),
      mode === "sale" ? null : note(HONOR),
    ],
  });
}
