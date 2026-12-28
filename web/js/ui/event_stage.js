// MobileDirector: turns public events into what the phone shows, in four levels. It is the pocket
// version of client/scripts/hud/director.gd: it never decides a result and never makes anybody wait.
//
//   1. Cut-in: a face slashes over the board for a turning point. No finger ever touches it.
//   2. Spotlight: a card, or the duel of a fare, to read. A tap sends it away.
//   3. Cash delta by my money and a pulse on the space where it happened.
//   4. The journal, which gets every line (`store.feed`, see journal_sheet.js).
//
// Levels 1 and 2 share one queue. The keys live outside this layer, so nothing here covers them.

import { h } from "../dom.js";
import { describeEvent } from "../events_text.js";
import { die } from "../icons.js";
import { formatMoney, shortMoney } from "../money.js";
import { beatsOf } from "../reactions.js";
import { cardFace, castFace } from "./kit.js";

const CUT_IN_MS = 1_800;
const SPOTLIGHT_MS = 3_000;
const LONG_SPOTLIGHT_MS = 3_500;
/** Rules longer than this get the longer time. */
const LONG_RULE = 60;
/** A tap that was meant for something else does not send the card away. */
const DEAF_MS = 400;
const DELTA_MS = 1_100;
const MOST_WAITING = 2;
/** Whatever waited more than this is old news: the journal has it. */
const STALE_MS = 6_500;

const CUT_IN = 1;
const SPOTLIGHT = 2;

export class MobileDirector {
  constructor({ store, board }) {
    this._store = store;
    this._board = board;
    this._queue = [];
    this._now = null;
    this._timer = null;
    this._deltaTimer = null;
    this.element = h("div", { class: "event-stage", role: "status" });
    this.delta = h("div", { class: "cash-delta", role: "status" });
  }

  /** Leaving, a new match or its end: whatever was being told is over, and no clock stays behind. */
  clear() {
    window.clearTimeout(this._timer);
    window.clearTimeout(this._deltaTimer);
    this._timer = null;
    this._now = null;
    this._queue = [];
    this.element.replaceChildren();
    this.delta.replaceChildren();
  }

  /** Call it after the store has the new state. `before` is the view that the events changed. */
  perform(events, before) {
    const store = this._store;
    const { view } = store;
    if (events.some((e) => e.event === "match_finished")) this.clear();
    this._showDelta(view.my_cash - (before?.my_cash ?? view.my_cash));
    this._pointAt(events, before);
    // A sabotage has seconds to be answered: cards leave the table at once.
    if (view.attack) this._dropSpotlights();
    const scenes = events.map((event, index) => this._scene(event, events.slice(index + 1), before)).filter(Boolean);
    for (const scene of scenes) this._ask(scene);
    // Nobody reads anything before the pawn gets there.
    if (!this._now && this._timer === null && this._queue.length) {
      this._timer = window.setTimeout(() => this._next(), this._board.walkMs());
    }
  }

  // --- Level 3 ---

  _showDelta(cents) {
    if (!cents) return;
    window.clearTimeout(this._deltaTimer);
    this.delta.replaceChildren(h("span", { class: cents > 0 ? "is-gain" : "is-loss" }, `${cents > 0 ? "+" : "−"}${shortMoney(Math.abs(cents))}`));
    this._deltaTimer = window.setTimeout(() => this.delta.replaceChildren(), DELTA_MS);
  }

  /** The camera goes where the play went, and the last space involved lights up. */
  _pointAt(events, before) {
    const store = this._store;
    const { phase } = store.view;
    let goes = null;
    let lights = null;
    let hasWalk = false;
    for (const event of events) {
      if (event.event === "dice_rolled" || event.event === "player_moved") {
        goes = event.to;
        lights = event.to;
        hasWalk = true;
      } else if (event.event === "property_bought" || event.event === "building_raised") {
        lights = store.propertySpaceIndex(event.property);
        hasWalk = false;
      } else if (event.event === "gift_opened") {
        lights = event.space;
      }
    }
    if (goes === null && phase.kind === "awaiting_purchase" && before?.phase.kind !== "awaiting_purchase") goes = store.propertySpaceIndex(phase.property);
    if (goes !== null) this._board.follow(goes);
    if (lights !== null) this._board.pulse(lights, hasWalk ? this._board.walkMs() : 0);
  }

  // --- The queue of levels 1 and 2 ---

  _ask(scene) {
    if (scene.level === SPOTLIGHT && this._store.view.attack) return;
    // Away from the board only what happens to me may come over what I am reading.
    if (this._store.activeTab !== "mesa" && !scene.isMine) return;
    scene.born = Date.now();
    // A turning point does not wait for small talk.
    if (scene.level === CUT_IN) this._queue = this._queue.filter((old) => old.level === CUT_IN || old.isMine);
    this._queue.push(scene);
    while (this._queue.length > MOST_WAITING) {
      const minor = this._queue.findIndex((old) => !old.isMine);
      this._queue.splice(Math.max(0, minor), 1);
    }
  }

  _dropSpotlights() {
    this._queue = this._queue.filter((scene) => scene.level !== SPOTLIGHT);
    if (this._now?.level === SPOTLIGHT) this._next();
  }

  _next() {
    window.clearTimeout(this._timer);
    this._timer = null;
    this.element.replaceChildren();
    do this._now = this._queue.shift() ?? null;
    while (this._now && Date.now() - this._now.born > STALE_MS);
    if (!this._now) return;
    this._now.shownAt = Date.now();
    this.element.append(this._now.build());
    this._timer = window.setTimeout(() => this._next(), this._now.ms);
  }

  _dismiss() {
    if (this._now?.level === SPOTLIGHT && Date.now() - this._now.shownAt > DEAF_MS) this._next();
  }

  // --- What each event becomes ---

  _scene(event, rest, before) {
    const store = this._store;
    const who = store.youOrName(event.player);
    const isMe = event.player === store.me;
    switch (event.event) {
      case "card_drawn": {
        const isSecret = (event.code ?? null) === null;
        const code = event.code ?? (isMe ? this._newCard(before) : null);
        if (!code) return null;
        if (isSecret) return this._card({ code, headline: "Carta para a sua mão", seal: "Só você vê", isMine: true });
        const amount = rest.find((e) => e.event === "card_effect" && e.code === code && e.amount)?.amount;
        return this._card({ code, player: event.player, headline: `${who} tirou Sorte ou Revés`, isMine: isMe, ...this._price(amount, this._isCost(code, event.player, rest)) });
      }
      case "city_event": {
        const place = store.matchStart.board.neighborhoods.find((n) => n.id === event.neighborhood);
        return this._card({ code: event.code, headline: "Evento da cidade", stamp: place ? `Só em ${place.name}` : "Na cidade inteira", isMine: true });
      }
      case "gift_opened": {
        const { gift } = event;
        const price = gift.amount ? this._price(gift.amount, gift.type === "coal") : { stamp: (gift.property ?? null) === null ? "" : store.propertyShort(gift.property) };
        return this._card({ code: `gift_${gift.type}`, player: event.player, headline: `${who} abriu um presente`, isMine: isMe, ...price });
      }
      case "card_effect":
        return ["boost", "defense"].includes(store.cardInfo(event.code).family)
          ? this._card({ code: event.code, player: event.player, headline: `${who} usou uma carta`, isMine: isMe })
          : null;
      case "fare_rolled":
        // The bank pays it, so there is no duel.
        return rest.some((e) => e.event === "rent_covered") ? null : this._duel(event);
      case "gift_train_arrived":
        return this._cutIn(null, "Trem de Natal!", describeEvent(event, store), "green", true);
      default: {
        const beats = beatsOf(event, store, before);
        const star = beats.find((beat) => beat.big);
        if (!star) return null;
        const tone = star.pose === "smug" && event.event !== "attack_opened" ? "gold" : "red";
        return this._cutIn(star, `${store.youOrName(star.player)} ${star.title}!`, describeEvent(event, store), tone, beats.some((beat) => beat.player === store.me));
      }
    }
  }

  /** The card that is in my hand now and was not there before. */
  _newCard(before) {
    const had = new Set((before?.my_cards || []).map((c) => c.id));
    return (this._store.view.my_cards || []).find((c) => !had.has(c.id))?.code ?? null;
  }

  /** A bet is lost when an obligation comes after it. The other cards say it themselves. */
  _isCost(code, player, rest) {
    const info = this._store.cardInfo(code);
    return info.bet ? rest.some((e) => e.event.startsWith("obligation_") && e.player === player) : info.cost;
  }

  _price(amount, isCost) {
    return amount ? { stamp: `${isCost ? "Paga" : "Recebe"} ${shortMoney(amount)}`, tone: isCost ? "red" : "green" } : {};
  }

  // --- Drawing ---

  _face(player, pose, cls) {
    return castFace(this._store, this._store.member(player)?.character ?? 0, cls, pose);
  }

  _cutIn(star, title, line, tone, isMine) {
    return {
      level: CUT_IN,
      ms: CUT_IN_MS,
      isMine,
      build: () =>
        h("div", { class: `cutin cutin--${tone}` },
          star ? h("span", { class: "cutin-face" }, h("img", { src: this._store.playerPortrait(star.player, star.pose), alt: "" })) : null,
          h("div", { class: "cutin-text" }, h("strong", null, title), h("span", null, line))),
    };
  }

  _spotlight({ headline, player = null, seal = "", isMine, ms, body }) {
    return {
      level: SPOTLIGHT,
      ms,
      isMine,
      build: () =>
        h("button", { class: "spot", type: "button", onClick: () => this._dismiss() },
          h("span", { class: "spot-head" }, player === null ? null : this._face(player, this._store.moods.pose(player), "face--sm"), h("span", { class: "grow" }, headline), seal ? h("b", { class: "seal" }, seal) : null),
          body(),
          h("span", { class: "spot-foot" }, "Toque para continuar", h("i", { style: { animationDuration: `${ms}ms` } }))),
    };
  }

  _card({ code, stamp = "", tone = "ink", ...rest }) {
    const isLong = this._store.cardInfo(code).rule.length > LONG_RULE;
    return this._spotlight({
      ...rest,
      ms: isLong ? LONG_SPOTLIGHT_MS : SPOTLIGHT_MS,
      body: () => cardFace(this._store, code, stamp ? h("b", { class: `verdict verdict--${tone}` }, stamp) : null),
    });
  }

  _duel(event) {
    const store = this._store;
    const [a, b] = event.dice;
    const isMine = event.player === store.me || event.owner === store.me;
    const verb = event.owner === store.me ? "Você recebe" : event.player === store.me ? "Você paga" : "Tarifa de";
    return this._spotlight({
      headline: `Tarifa na ${store.propertyShort(event.property)}`,
      isMine,
      ms: LONG_SPOTLIGHT_MS,
      body: () =>
        h("div", { class: "duel" },
          h("div", { class: "duel-row" },
            h("div", null, this._face(event.player, "loss", ""), h("small", null, store.youOrName(event.player))),
            h("div", { class: "duel-dice" }, die(a), die(b), h("strong", null, `${a + b} ×`), h("small", null, shortMoney(event.per_pip))),
            h("div", null, this._face(event.owner, "smug", ""), h("small", null, store.youOrName(event.owner)))),
          h("b", { class: `verdict verdict--${event.owner === store.me ? "green" : "red"}` }, `${verb} ${formatMoney(event.amount)}`)),
    });
  }
}
