// Pieces shared by every screen: keys, faces, tags, the street plate and the money field.
// Phone counterpart of client/scripts/kit/.

import { h } from "../dom.js";
import { icon } from "../icons.js";
import { formatMoney, parseMoneyInput } from "../money.js";

/** A key with a body. `tone`: gold (main), paper (alternative), red (interruption), green, dark. */
export function key(word, onClick, { tone = "gold", ico = null, cls = "", disabled = false, label = null } = {}) {
  return h(
    "button",
    { class: `key key--${tone} ${cls}`, type: "button", disabled, onClick, "aria-label": label },
    ico ? icon(ico, { solid: true }) : null,
    word ? h("span", { class: "key-word" }, word) : null
  );
}

/** A framed face over the colour of its owner. With `player`, it reacts to what happens. */
export function face(store, player, cls = "") {
  return h(
    "span",
    { class: `face ${cls}`, style: { backgroundColor: store.playerColor(player) } },
    h("img", { src: store.playerPortrait(player), alt: "", decoding: "async", draggable: "false", dataset: { mood: player } })
  );
}

/** A character that is not at the table yet. */
export function castFace(store, character, cls = "", pose = "calm") {
  return h(
    "span",
    { class: `face ${cls}`, style: { backgroundColor: store.person(character).color } },
    h("img", { src: store.portraitUrl(character, pose), alt: "", decoding: "async", draggable: "false" })
  );
}

export function tag(text, tone = "ink", style = null) {
  return h("span", { class: `tag tag--${tone}`, style }, text);
}

/** Slanted title of a block of paper. */
export function head(text, ico = null, tone = "gold", extra = null) {
  return h("div", { class: `head head--${tone}` }, ico ? icon(ico, { solid: true }) : null, h("span", { class: "grow" }, text), extra);
}

export function section(text, count = null) {
  return h("h2", { class: "section" }, text, count ? h("b", null, count) : null);
}

export function row(name, value, cls = "") {
  return h("div", { class: `fact ${cls}` }, h("span", null, name), h("b", null, value));
}

export function note(text, cls = "") {
  return h("p", { class: `note ${cls}` }, text);
}

export function field(name, control) {
  return h("label", { class: "field" }, h("span", { class: "field-label" }, name), control);
}

export function select(items, value, onChange) {
  return h(
    "select",
    { class: "input", onChange: (ev) => onChange?.(ev.target.value) },
    items.map(([id, text]) => h("option", { value: id, selected: String(id) === String(value) }, text))
  );
}

const QUICK = [["+10 mil", 1_000_000], ["+100 mil", 10_000_000], ["+1 mi", 100_000_000]];

/** Typed money, in whole cents. `get()` gives `null` while what is written makes no sense. */
export function moneyField(cents = 0, onChange = null) {
  const echo = h("small", { class: "money-echo" });
  const input = h("input", {
    class: "input",
    type: "text",
    inputMode: "decimal",
    autocomplete: "off",
    placeholder: "Ex.: 150 mil ou 1,2 mi",
    value: cents > 0 ? formatMoney(cents).replace("R$ ", "").replace(/,00$/, "") : "",
  });
  const get = () => parseMoneyInput(input.value);
  const write = () => {
    const now = get();
    echo.textContent = now === null ? "Não entendi esse valor." : formatMoney(now);
    echo.classList.toggle("is-wrong", now === null);
  };
  const say = () => {
    write();
    onChange?.();
  };
  const put = (value) => {
    input.value = value > 0 ? formatMoney(value).replace("R$ ", "").replace(/,00$/, "") : "";
    say();
  };
  input.addEventListener("input", say);
  const el = h(
    "div",
    { class: "money" },
    input,
    h(
      "div",
      { class: "money-keys" },
      QUICK.map(([text, step]) => h("button", { type: "button", class: "chip-key", onClick: () => put((get() || 0) + step) }, text)),
      h("button", { type: "button", class: "chip-key", onClick: () => put(0) }, "Zerar")
    ),
    echo
  );
  write();
  return { el, get, put };
}

/** The blue plate of the corners of Santo André. Companies get a plate of ink. */
export function streetPlate(store, propId, cls = "") {
  const space = store.spaceData(store.propertySpaceIndex(propId));
  const nh = store.neighborhoodOf(propId);
  const isStreet = space.kind === "street";
  const cut = isStreet ? space.name.indexOf(" ") : -1;
  return h(
    "div",
    { class: `plate ${isStreet ? "" : "plate--company"} ${cls}` },
    h(
      "div",
      { class: "plate-text" },
      h("small", null, isStreet ? space.name.slice(0, cut) : "Companhia"),
      h("strong", null, space.name.slice(cut + 1)),
      h("div", { class: "plate-foot" }, h("span", null, `nº ${String(store.propertySpaceIndex(propId) + 1).padStart(2, "0")}`), h("span", null, nh ? `B. ${nh.name}` : "Santo André"))
    ),
    h("div", { class: "plate-badge", style: { backgroundColor: nh ? nh.color : "#8fb9cc" } }, icon(isStreet ? space.neighborhood : space.sector))
  );
}

/** A card of the deck, face up. */
export function cardFace(store, code, extra = null) {
  const info = store.cardInfo(code);
  const family = store.familyInfo(info.family);
  return h(
    "article",
    { class: "deck-card", style: { "--family": family.color } },
    h("header", null, h("span", null, family.name), h("i", { "aria-hidden": "true" }, "///")),
    h("div", { class: "deck-art" }, icon(info.icon || "cards", { solid: true })),
    h("h3", null, info.title),
    h("p", null, info.rule),
    extra
  );
}
