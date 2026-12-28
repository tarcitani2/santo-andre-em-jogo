// Sheet of any space of the board: the street plate, the numbers and what can be done there.

import { h } from "../dom.js";
import { icon } from "../icons.js";
import { formatBps, formatMoney, shortMoney } from "../money.js";
import { WORKS_ICONS, WORKS_NAMES } from "../store.js";
import { field, head, key, moneyField, note, row, select, streetPlate, tag } from "./kit.js";
import { closeModal, confirmSheet, openSheet, showToast } from "./modal.js";

const SPACE_NOTES = {
  start: "Quem passa por aqui recebe o salário, uma vez por volta.",
  chance: "Tire uma carta. Pode ser dinheiro, pode ser cadeia.",
  city_event: "Alguma coisa acontece com a cidade inteira.",
  jail: "Quem para aqui está só de visita. Quem está preso recebe aluguel, mas não anda, não compra e não constrói.",
  go_to_jail: "Vai direto para a prisão, sem passar pelo Início.",
  rest: "Ninguém cobra nada hoje.",
  tax: "O banco cobra na hora.",
  refund: "O banco devolve na hora.",
};
const MOST_VISITS = 10;

function openPermitForm({ store, orders, propertyId, neighborId }) {
  const fee = moneyField(0);
  const street = select([["", "Sem passe livre"], ...store.propertiesOf(store.me).map((id) => [id, store.propertyShort(id)])], "");
  const visits = select(Array.from({ length: MOST_VISITS }, (_, i) => [i + 1, `${i + 1} visita${i ? "s" : ""} grátis`]), 1);
  openSheet({
    title: "Pedir licença",
    subtitle: `${store.nameOf(store.propertyView(neighborId)?.owner)} é dono de ${store.propertyShort(neighborId)}, ao lado de ${store.propertyShort(propertyId)}.`,
    body: [
      field("Taxa oferecida", fee.el),
      field("Passe livre em rua sua (opcional)", street),
      field("Visitas do passe", visits),
      key("Enviar pedido", () => {
        const cents = fee.get();
        if (cents === null) {
          showToast("Digite um valor válido.");
          return;
        }
        orders.requestPermit(propertyId, neighborId, cents, street.value === "" ? null : { property: Number(street.value), visits: Number(visits.value) });
        closeModal();
      }, { ico: "doc" }),
    ],
  });
}

/** My streets in a list, for whoever needs money and does not want to hunt on the board. */
export function openMyStreets({ store, open }) {
  openSheet({
    title: "Minhas ruas",
    live: () => {
      const mine = store.propertiesOf(store.me);
      if (!mine.length) return [h("p", { class: "lead" }, "Você ainda não tem título nenhum.")];
      return mine.map((id) => {
        const prop = store.propertyView(id);
        return h("button", { class: "line-key", type: "button", onClick: () => open.property(store.propertySpaceIndex(id)) },
          h("i", { class: "swatch", style: { backgroundColor: store.neighborhoodOf(id)?.color || "#8fb9cc" } }),
          h("span", { class: "grow" }, store.propertyShort(id), h("small", null, prop.mortgaged ? "em garantia" : `banco paga ${prop.bank_price ? shortMoney(prop.bank_price) : "—"}`)),
          h("b", null, shortMoney(prop.quote)), icon("right"));
      });
    },
  });
}

/** `open` has the ways out: `property`, `offer`, `sale`. */
export function openPropertySheet({ store, orders, spaceIdx, open, onClose }) {
  const space = store.spaceData(spaceIdx);
  if (!space) return;
  const count = store.matchStart.board.spaces.length;
  const step = (by) => open.property((spaceIdx + by + count) % count);
  const propId = store.propertyAtSpace(spaceIdx);
  openSheet({
    title: `Casa ${String(spaceIdx + 1).padStart(2, "0")}`,
    tone: propId === null ? "gold" : "blue",
    onClose,
    nav: h("div", { class: "sheet-nav" },
      h("button", { class: "square-key", type: "button", "aria-label": "Casa anterior", onClick: () => step(-1) }, icon("left", { solid: true })),
      h("button", { class: "square-key", type: "button", "aria-label": "Próxima casa", onClick: () => step(1) }, icon("right", { solid: true }))),
    live: () => (propId === null ? specialSpace(store, space) : deed({ store, orders, propId, open })),
  });
}

function specialSpace(store, space) {
  const amount = space.kind === "start" ? store.matchStart.salary : space.amount;
  return [
    h("div", { class: `emblem emblem--${space.kind}` }, icon(space.kind), h("strong", null, space.name)),
    h("p", { class: "lead" }, SPACE_NOTES[space.kind] || ""),
    amount ? row(space.kind === "tax" ? "Pague" : "Receba", formatMoney(amount), "fact--big") : null,
    space.kind === "jail" ? store.view.players.filter((p) => store.isJailed(p.id) && !p.bankrupt).map((p) => row(`${store.youOrName(p.id)} na prisão`, `${p.jailed} tentativa${p.jailed === 1 ? "" : "s"}`)) : null,
  ];
}

function deed({ store, orders, propId, open }) {
  const prop = store.propertyView(propId);
  const space = store.spaceData(store.propertySpaceIndex(propId));
  const isStreet = space.kind === "street";
  const owner = prop.owner;
  const parts = [
    streetPlate(store, propId),
    h("div", { class: "row" },
      owner === null ? tag("À venda no banco", "gold") : tag(owner === store.me ? "Sua" : `De ${store.playerName(owner)}`, "own", { backgroundColor: store.playerColor(owner) }),
      prop.mortgaged ? tag("Em garantia", "debt") : null,
      (prop.effects || []).map((e) => tag(`${store.cardInfo(e.code).title} · ${e.rounds_left} rod.`, "red"))),
    space.note ? note(space.note) : null,
    row("Cotação", formatMoney(prop.quote), "fact--big"),
    row(isStreet ? "Aluguel por visita" : "Tarifa por ponto", formatMoney(prop.rent)),
  ];
  if (isStreet) {
    const { kind, level = 0 } = prop.building || {};
    parts.push(h("div", { class: "fact" },
      h("span", null, kind ? `Obra ${WORKS_NAMES[kind].toLowerCase()}` : "Sem obra"),
      h("b", { class: "levels", "aria-label": `Nível ${level} de 3` }, kind ? icon(WORKS_ICONS[kind], { solid: true }) : null, [1, 2, 3].map((n) => h("i", { class: n <= level ? "is-on" : "" })))));
  }
  for (const s of prop.shares || []) parts.push(row(`${store.youOrName(s.player)} recebe`, `${formatBps(s.bps)} do aluguel`));
  for (const p of prop.passes || []) parts.push(row(`${store.youOrName(p.player)} tem passe livre`, `${p.visits} visita${p.visits === 1 ? "" : "s"}`));
  if (owner === store.me) parts.push(...ownerKeys({ store, orders, propId, prop, space, open }));
  else if (owner !== null) parts.push(...rivalKeys({ store, orders, propId, owner, open }));
  return parts;
}

function rivalKeys({ store, orders, propId, owner, open }) {
  const parts = [];
  for (const sale of store.view.sales || []) {
    if (sale.owner !== owner || !sale.terms.receives.properties.includes(propId)) continue;
    parts.push(
      note(`Anunciada por ${store.describeSide(sale.terms.gives, sale.shown).join(", ") || "nada"}.`),
      h("div", { dataset: { sale: sale.id } }, key("Aceitar o anúncio", () => { closeModal(); orders.acceptSale(sale.id); }, { ico: "check" }))
    );
  }
  if (!store.playerState(store.me)?.bankrupt) parts.push(key(`Propor negócio a ${store.playerName(owner)}`, () => open.offer(owner, propId), { tone: parts.length ? "paper" : "gold", ico: "trade" }));
  return parts;
}

function ownerKeys({ store, orders, propId, prop, space, open }) {
  const parts = [];
  const mayManage = store.mayManage();
  if (prop.build_options?.length) {
    parts.push(head("Construir", "crane", "green"));
    for (const opt of prop.build_options) {
      const isShort = store.view.my_cash < opt.cost;
      parts.push(h("button", { class: "line-key", type: "button", disabled: isShort || !mayManage, onClick: () => { closeModal(); orders.build(propId, opt.kind); } },
        icon(WORKS_ICONS[opt.kind], { solid: true }),
        h("span", { class: "grow" }, `${WORKS_NAMES[opt.kind]} nível ${opt.level}`, h("small", null, `aluguel vai a ${shortMoney(opt.rent)}${isShort ? " · falta dinheiro" : ""}`)),
        h("b", null, shortMoney(opt.cost))));
    }
    if (!mayManage) parts.push(note("Só na sua vez, antes dos dados ou de encerrar."));
  } else if (space.kind === "street" && (prop.building?.level || 0) < 3) {
    parts.push(note("Para construir, pare aqui de novo. Só uma obra por vez de jogar."));
  }

  // One signature covers every street of the same neighbour, so each one is asked once.
  const signers = new Set();
  for (const neighborId of prop.missing_permits || []) {
    const signer = store.propertyView(neighborId)?.owner;
    if (signers.has(signer)) continue;
    signers.add(signer);
    const isWaiting = (store.view.permit_requests || []).some((r) => r.property === propId && store.propertyView(r.neighbor)?.owner === signer);
    parts.push(isWaiting
      ? note(`Licença pedida. ${store.nameOf(signer)} ainda não respondeu.`)
      : key(`Pedir licença a ${store.nameOf(signer)}`, () => openPermitForm({ store, orders, propertyId: propId, neighborId }), { tone: "paper", ico: "doc" }));
  }

  parts.push(key("Anunciar venda", () => open.sale(propId), { ico: "megaphone" }));
  if ((prop.sell_value ?? null) !== null) {
    parts.push(key(`Vender um nível por ${shortMoney(prop.sell_value)}`, () => { closeModal(); orders.sellBuilding(propId); }, { tone: "paper", ico: "rate_down", disabled: !store.isMyTurn() }));
  }
  if ((prop.bank_price ?? null) !== null) {
    parts.push(key(`Vender ao banco por ${shortMoney(prop.bank_price)}`, () => confirmSheet({
      title: "Vender ao banco?",
      message: `O banco paga ${formatMoney(prop.bank_price)} por ${space.name}. Não tem volta.`,
      confirmText: "Vender",
      danger: true,
      onConfirm: () => orders.sellToBank(propId),
    }), { tone: "red", ico: "bank", disabled: !store.isMyTurn() || store.isJailed(store.me) }));
  }
  return parts;
}
