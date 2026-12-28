// The board, drawn as the printed face of the desk client (table/board_face.gd), with a camera
// that pans with one finger and zooms with two. The <svg> is born once per match: an update only
// redraws the spaces that changed, and a gesture only moves the viewBox.

import { h, patch, prefersStillness, svgEl } from "../dom.js";
import { die, iconPath } from "../icons.js";
import { shortMoney } from "../money.js";
import { WEATHER_ICONS, WEATHER_LABELS, WORKS_ICONS, WORKS_SHORT } from "../store.js";

const CELL = 84;
/** Wood that always shows around the board. */
const RIM = 14;
const MOST_ZOOM = 6;
/** Wood above the whole board, in pixels. It stays put when the bar below grows or shrinks. */
const HEADROOM_PX = 26;
/** Fingers shake: less than this is still a tap. */
const TAP_SLOP = 8;
/** Below this many pixels per space, names give way to larger drawings. */
const FAR_CELL_PX = 46;
/** A tap this close to a space counts as on it. */
const FINGER_PX = 22;
const STEP_MS = 130;
/** How large a space gets when the camera follows the play, and how long it takes to go there. */
const FOLLOW_CELL_PX = 78;
const GLIDE_MS = 350;
const PULSE_MS = 550;

const INK = "#131014";
const SPECIAL = {
  start: ["Início", "#66b89e"],
  chance: ["Sorte", "#f4b025"],
  city_event: ["Evento", "#cc262e"],
  tax: ["Imposto", "#f0878f"],
  refund: ["Restituição", "#66b89e"],
  jail: ["Prisão", "#b9b4cc"],
  go_to_jail: ["Vai preso", "#cc262e"],
  rest: ["Feriado", "#f4b025"],
  company: ["", "#8fb9cc"],
};
const WEATHER_PAPER = { clear: "#f3e4c4", rain: "#c9d3d2", storm: "#a9b0ba", fog: "#dcdad2", blackout: "#8d8078" };

/** The old station in the middle of the table: `[path, fill]`, on a sheet of 360 by 170. */
const STATION = [
  ["M0 0H360V170H0Z", "#cdbfa5"], ["M236 18H352V84H236Z", "#a9b884"],
  ["M40 124H196V156H40Z", "#f4e3bd"], ["M46 129H190V151H46Z", "#4d93b8"],
  ["M28 62H98V100H28ZM156 62H226V100H156Z", "#eac67c"], ["M22 62L34 26H98V62ZM232 62L220 26H156V62Z", "#c4532f"],
  ["M94 58H160V108H94Z", "#eac67c"], ["M88 58L98 14H156L166 58Z", "#d96638"], ["M116 78H138V108H116Z", "#3a2a26"],
  ["M38 74H50V88H38ZM60 74H72V88H60ZM182 74H194V88H182ZM204 74H216V88H204Z", "#3a2a26"],
  ["M240 34H284V112H240Z", "#f4e3bd"], ["M234 34L244 6H280L290 34Z", "#7a5a45"], ["M262 44A10 10 0 1 0 262 64A10 10 0 1 0 262 44Z", "#fff6e4"],
  ["M250 74H274V92H250Z", "#b5402c"], ["M300 34H346V62H300Z", "#c4532f"],
  ["M18 104A15 15 0 1 0 18 134A15 15 0 1 0 18 104ZM330 64A15 15 0 1 0 330 94A15 15 0 1 0 330 64Z", "#6f9a4a"],
  ["M308 72A13 13 0 1 0 308 98A13 13 0 1 0 308 72Z", "#557f3d"],
  ["M212 128H356V134H212ZM212 148H356V154H212Z", "#6a6064"], ["M244 118H340V146H244Z", "#8fb9cc"], ["M252 123H268V134H252ZM276 123H292V134H276ZM300 123H316V134H300Z", "#fff6e4"],
];

function cellOf(index, columns, rows) {
  const right = columns - 1;
  const bottom = rows - 1;
  if (index <= right) return [index, 0];
  if (index <= right + bottom) return [right, index - right];
  if (index <= 2 * right + bottom) return [right - (index - right - bottom), bottom];
  return [0, bottom - (index - 2 * right - bottom)];
}

function text(x, y, size, words, attrs = {}) {
  return svgEl("text", { x, y, "font-size": size, "text-anchor": "middle", fill: INK, ...attrs }, words);
}

function drawing(name, cx, cy, side, attrs = {}) {
  return svgEl("path", { d: iconPath(name), transform: `translate(${cx - side / 2} ${cy - side / 2}) scale(${side / 32})`, fill: "none", stroke: INK, "stroke-width": 3, ...attrs });
}

/** One or two lines, never a word broken in half. */
function twoLines(name) {
  const words = name.split(" ");
  if (name.length <= 10 || words.length === 1) return [name];
  let best = 1;
  const width = (cut) => Math.max(words.slice(0, cut).join(" ").length, words.slice(cut).join(" ").length);
  for (let cut = 2; cut < words.length; cut++) if (width(cut) < width(best)) best = cut;
  return [words.slice(0, best).join(" "), words.slice(best).join(" ")];
}

export class BoardView {
  constructor({ store, onSelectSpace }) {
    this._store = store;
    this._onSelectSpace = onSelectSpace;
    this._match = null;
    this._stage = { w: 0, h: 0 };
    /** Middle of the view, in units of the board, and pixels per unit. */
    this._camera = { x: 0, y: 0, k: 0 };
    this._isFit = true;
    /** The camera goes after the play until somebody moves it by hand. */
    this._isFollowing = true;
    this._frame = 0;
    this._glideFrame = 0;
    this._pointers = new Map();
    this._isGesture = false;
    this.stage = h("div", { class: "board-stage" });
    this.dice = h("div", { class: "dice", "aria-live": "polite" });
    this.tools = h(
      "div",
      { class: "board-tools" },
      this.dice,
      h("div", { class: "board-keys" },
        this._key("−", "Afastar", () => this._zoomBy(0.7)),
        this._key("+", "Aproximar", () => this._zoomBy(1.45)),
        this._key("100%", "Ver o tabuleiro inteiro", () => this._showAll()),
        this._followKey = this._key("Vez", "Seguir a jogada", () => this._goToTurn()))
    );
    this._setFollowing(true);
    new ResizeObserver(([entry]) => {
      this._stage = { w: entry.contentRect.width, h: entry.contentRect.height };
      if (this._isFit) this._fit();
      else this._look();
    }).observe(this.stage);
  }

  _key(word, label, onClick) {
    return h("button", { class: "square-key", type: "button", "aria-label": label, onClick }, word);
  }

  update() {
    const { matchStart, view } = this._store;
    if (!matchStart || !view) return;
    if (this._match !== matchStart.property_spaces) this._build(matchStart);
    matchStart.board.spaces.forEach((space, index) => this._drawCell(space, index));
    this._drawMiddle();
    this._movePawns();
    this._showDice();
  }

  /** How long the pawn of the turn still has to walk. */
  walkMs() {
    const moving = [...(this._pawns?.values() || [])].flatMap((pawn) => pawn.el.getAnimations?.() || []);
    return Math.max(0, ...moving.map((run) => run.effect.getTiming().duration - (run.currentTime || 0)));
  }

  /** New dice on the table: they jump into the tray. */
  roll() {
    if (prefersStillness()) return;
    this.dice.classList.remove("is-rolling");
    // Starts the animation again when the same person rolls twice in a row.
    void this.dice.offsetWidth;
    this.dice.classList.add("is-rolling");
  }

  /** Leaving the match: no frame and no animation stays behind. */
  stop() {
    this._cancelGlide();
    cancelAnimationFrame(this._frame);
    this._frame = 0;
    this._light?.getAnimations?.().forEach((run) => run.cancel());
    this._pointers.clear();
  }

  /** Lights up one space for a moment, after `delay`. */
  pulse(space, delay = 0) {
    if (!this._light?.animate) return;
    const { columns, rows } = this._store.matchStart.board;
    const [col, line] = cellOf(space, columns, rows);
    this._light.parentNode.setAttribute("transform", `translate(${(col + 0.5) * CELL} ${(line + 0.5) * CELL})`);
    this._light.getAnimations().forEach((run) => run.cancel());
    const frames = prefersStillness()
      ? [{ opacity: 1 }, { opacity: 0 }]
      : [{ opacity: 1, transform: "scale(0.9)" }, { opacity: 0, transform: "scale(1.35)" }];
    this._light.animate(frames, { duration: PULSE_MS, iterations: 2, delay, easing: "ease-out" });
  }

  /** Something happened at this space. Whoever took the camera by hand keeps it. */
  follow(space) {
    if (!this._isFollowing || !this._size || this._pointers.size) return;
    const { columns, rows } = this._store.matchStart.board;
    const [col, line] = cellOf(space, columns, rows);
    this._isFit = false;
    this._glideTo({ x: (col + 0.5) * CELL, y: (line + 0.5) * CELL, k: Math.max(this._fitScale(), FOLLOW_CELL_PX / CELL) });
  }

  _setFollowing(isOn) {
    this._isFollowing = isOn;
    this._followKey.classList.toggle("is-on", isOn);
    this._followKey.setAttribute("aria-pressed", String(isOn));
  }

  _build(start) {
    this._match = start.property_spaces;
    this._setFollowing(true);
    const { columns, rows } = start.board;
    this._size = { w: columns * CELL, h: rows * CELL };
    this._cells = start.board.spaces.map(() => ({ seen: "", el: svgEl("g") }));
    this._middle = svgEl("g");
    this._pawnLayer = svgEl("g");
    this._pawns = new Map();
    this._glass = svgEl("rect", { x: -9999, y: -9999, width: 29999, height: 29999, fill: "transparent" });
    const { w, h: tall } = this._size;
    this._svg = svgEl(
      "svg",
      { class: "board", role: "img", "aria-label": "Tabuleiro de Santo André. Toque em uma casa para ver os detalhes." },
      svgEl("defs", null, svgEl("clipPath", { id: "pawn-clip" }, svgEl("circle", { r: 17 }))),
      svgEl("rect", { x: -4, y: 2, width: w + 20, height: tall + 20, fill: INK, opacity: 0.55 }),
      svgEl("rect", { x: -10, y: -10, width: w + 20, height: tall + 20, fill: "#3f5263", stroke: INK, "stroke-width": 4 }),
      svgEl("rect", { width: w, height: tall, fill: INK }),
      this._middle,
      this._cells.map((cell) => cell.el),
      this._pawnLayer,
      this._glass
    );
    this._light = svgEl("rect", { x: -CELL / 2, y: -CELL / 2, width: CELL, height: CELL, fill: "none", stroke: "#f4b025", "stroke-width": 9, opacity: 0 });
    this._pawnLayer.before(svgEl("g", null, this._light));
    this._middleSeen = "";
    this.stage.replaceChildren(this._svg);
    this._listen(this._svg);
    this._fit();
  }

  // --- Drawing ---

  _drawCell(space, index) {
    const store = this._store;
    const { columns, rows, neighborhoods } = store.matchStart.board;
    const propId = store.propertyAtSpace(index);
    const prop = propId === null ? null : store.propertyView(propId);
    const owner = prop?.owner ?? null;
    const train = store.view.gift_train;
    const gift = train?.gifts?.includes(index) ? (train.golden === index ? 2 : 1) : 0;
    const isPicked = store.selectedSpace === index;
    const look = JSON.stringify([owner, owner === null ? 0 : store.playerColor(owner), prop?.building, prop?.mortgaged, prop?.effects?.length, prop?.rent, prop?.quote, gift, isPicked]);
    const cell = this._cells[index];
    if (cell.seen === look) return;
    cell.seen = look;

    const isStreet = space.kind === "street";
    const place = isStreet ? neighborhoods.find((n) => n.id === space.neighborhood) : null;
    const [title, ground] = isStreet ? ["", "#f6e5c7"] : SPECIAL[space.kind] || SPECIAL.rest;
    const name = title || space.short || space.name;
    const parts = [svgEl("rect", { x: 1.5, y: 1.5, width: CELL - 3, height: CELL - 3, fill: ground })];
    if (place) parts.push(svgEl("path", { d: `M1.5 1.5H${CELL - 1.5}V15.5H1.5Z`, fill: place.color }), svgEl("path", { d: `M1.5 15.5H${CELL - 1.5}`, stroke: INK, "stroke-width": 2 }));

    if (prop?.building) {
      const { kind, level } = prop.building;
      parts.push(svgEl("g", { class: "glyph", transform: `translate(${CELL / 2} 33)` }, svgEl("g", null,
        svgEl("rect", { x: -25, y: -13, width: 50, height: 25, rx: 3, fill: INK }),
        drawing(WORKS_ICONS[kind], -12, -0.5, 18, { stroke: level === 3 ? "#ffd35c" : "#fff6e4", "stroke-width": 3.6 }),
        text(12, 6, 17, `${WORKS_SHORT[kind]}${level}`, { class: "print", fill: level === 3 ? "#ffd35c" : "#fff6e4" }))));
    } else {
      const sign = isStreet ? space.neighborhood : space.sector || space.kind;
      parts.push(svgEl("g", { class: "glyph", transform: `translate(${CELL / 2} ${isStreet ? 33 : 29})` }, svgEl("g", null, drawing(sign, 0, 0, 27))));
    }

    const lines = twoLines(name);
    const widest = Math.max(...lines.map((line) => line.length));
    const size = Math.min(12.5, 118 / Math.max(widest, 1) + 1.6);
    const price = prop ? (owner === null ? prop.quote : prop.rent) : space.amount;
    parts.push(svgEl("g", { class: "near" },
      lines.map((line, row) => text(CELL / 2, (lines.length === 1 ? 59 : 54) + row * 11.5, size, line)),
      price ? text(CELL / 2, 76, 9, shortMoney(price), { opacity: 0.75 }) : null));

    if (owner !== null) {
      const color = store.playerColor(owner);
      parts.push(
        svgEl("rect", { x: 4, y: 4, width: CELL - 8, height: CELL - 8, fill: "none", stroke: color, "stroke-width": 5 }),
        svgEl("g", { class: "deed", transform: `translate(${CELL - 1.5} 1.5)` }, svgEl("g", null,
          svgEl("path", { d: "M-36 0H0V36Z", fill: color, stroke: INK, "stroke-width": 1.5 }),
          text(-11.5, 17, 17, [...store.playerName(owner)][0]?.toUpperCase() || "?", { class: "print", fill: "#fff6e4", stroke: INK, "stroke-width": 3, "paint-order": "stroke" }))));
    }
    if (prop?.mortgaged) {
      parts.push(svgEl("path", { d: "M4 46L34 17M4 66L54 17M12 80L74 20M34 80L80 36M56 80L80 57", stroke: "#8b1b2d", "stroke-width": 4, opacity: 0.6 }),
        svgEl("rect", { x: 4, y: 19, width: 26, height: 14, fill: "#8b1b2d", stroke: INK }), text(17, 30, 11, "HIP", { class: "print", fill: "#fff6e4" }));
    }
    if (prop?.effects?.length) parts.push(drawing("city_event", 14, 46, 20, { fill: "#cc262e" }));
    if (gift) parts.push(svgEl("g", { class: "deed", transform: "translate(16 66)" }, svgEl("g", null, svgEl("circle", { r: 13, fill: "#fff6e4", stroke: INK, "stroke-width": 2 }), drawing("gift", 0, 0, 18, { fill: gift === 2 ? "#f4b025" : "#e8483f" }))));
    if (isPicked) parts.push(svgEl("rect", { x: 1, y: 1, width: CELL - 2, height: CELL - 2, fill: "none", stroke: "#f4b025", "stroke-width": 7 }));

    const [col, line] = cellOf(index, columns, rows);
    cell.el.setAttribute("transform", `translate(${col * CELL} ${line * CELL})`);
    cell.el.replaceChildren(...parts);
  }

  _drawMiddle() {
    const store = this._store;
    const { city, gift_train: train } = store.view;
    const weather = city?.weather || "clear";
    const greeting = store.catalog.seasons[store.matchStart.season] || "";
    const rounds = (n) => (n === 1 ? "1 rodada" : `${n} rodadas`);
    const tags = (city?.events || []).slice(0, train ? 1 : 2).map((ev) => `${store.cardInfo(ev.code).title} · ${rounds(ev.rounds_left)}`);
    const look = JSON.stringify([weather, tags, greeting, train]);
    if (look === this._middleSeen) return;
    this._middleSeen = look;
    const { w, h: tall } = this._size;
    const cx = w / 2;
    const top = CELL + 6;
    const deck = (x, turn, word, color) =>
      svgEl("g", { transform: `translate(${x} ${top + 122}) rotate(${turn})` },
        svgEl("rect", { x: -41, y: -57, width: 92, height: 126, fill: INK }),
        svgEl("rect", { x: -46, y: -63, width: 92, height: 126, fill: color, stroke: INK, "stroke-width": 4 }),
        svgEl("path", { d: "M-36 -44H36M-36 -36H36M-36 40H36M-36 48H36", stroke: "#fff6e4", "stroke-width": 3 }),
        text(0, 9, 26, word, { class: "print", fill: "#fff6e4" }));
    const lines = [...tags, train ? `Trem de Natal: ${train.gifts.length} presente${train.gifts.length === 1 ? "" : "s"} · ${rounds(train.rounds_left)}` : null].filter(Boolean);
    this._middle.replaceChildren(
      svgEl("rect", { x: CELL + 2, y: CELL + 2, width: w - 2 * CELL - 4, height: tall - 2 * CELL - 4, fill: WEATHER_PAPER[weather] || WEATHER_PAPER.clear }),
      svgEl("rect", { x: CELL + 13, y: CELL + 13, width: w - 2 * CELL - 26, height: tall - 2 * CELL - 26, fill: "none", stroke: "#a08f73", "stroke-width": 2 }),
      svgEl("g", { transform: `translate(${cx - 198} ${top + 28}) scale(1.1)`, stroke: INK, "stroke-width": 2.6, "stroke-linejoin": "round" },
        STATION.map(([d, fill]) => svgEl("path", { d, fill }))),
      deck(CELL * 2.5, -7, "Evento", "#cc262e"),
      deck(w - CELL * 2.5, 6, "Sorte", "#2456a6"),
      text(cx, top + 314, 92, "Santo André", { class: "print" }),
      greeting ? text(cx, top + 358, 40, greeting, { fill: "#8b1b2d", "font-weight": 700 }) : null,
      svgEl("g", { transform: `translate(${cx} ${top + (greeting ? 410 : 378)})` },
        drawing(WEATHER_ICONS[weather] || weather, -150, -13, 46, { "stroke-width": 3.4 }),
        text(14, 2, 42, WEATHER_LABELS[weather] || "", { "font-weight": 700 })),
      ...lines.map((line, index) => svgEl("g", { transform: `translate(${cx} ${top + 462 + index * 58})` },
        svgEl("path", { d: "M-340 -27H348L340 27H-348Z", fill: line.startsWith("Trem") ? "#66b89e" : "#8fb9cc", stroke: INK, "stroke-width": 3 }),
        text(0, 12, 35, line, { "font-weight": 700 })))
    );
  }

  _spotOf(player) {
    const { columns, rows } = this._store.matchStart.board;
    const here = this._store.view.players.filter((p) => !p.bankrupt && p.position === player.position);
    const [col, line] = cellOf(player.position, columns, rows);
    const angle = (here.indexOf(player) / here.length) * Math.PI * 2 - Math.PI / 2;
    const spread = here.length === 1 ? 0 : here.length < 5 ? 17 : 24;
    return [(col + 0.5) * CELL + Math.cos(angle) * spread, (line + 0.5) * CELL + 4 + Math.sin(angle) * spread * 0.8];
  }

  _movePawns() {
    const store = this._store;
    const { columns, rows, spaces } = store.matchStart.board;
    const playing = new Set();
    for (const player of store.view.players) {
      if (player.bankrupt) continue;
      playing.add(player.id);
      const spot = this._spotOf(player);
      let pawn = this._pawns.get(player.id);
      if (!pawn) {
        const ring = svgEl("circle", { class: "pawn-ring", r: 24, fill: "#f4b025", stroke: INK, "stroke-width": 2 });
        pawn = { el: svgEl("g", { class: "pawn" }), ring, at: player.position, color: "" };
        this._pawns.set(player.id, pawn);
      }
      const color = store.playerColor(player.id);
      const url = store.playerPortrait(player.id);
      if (pawn.color !== color) {
        pawn.color = color;
        pawn.el.replaceChildren(svgEl("g", { class: "pawn-body" }, pawn.ring,
          svgEl("circle", { r: 19, fill: color, stroke: INK, "stroke-width": 3 }),
          svgEl("image", { href: url, x: -17, y: -16, width: 34, height: 34, "clip-path": "url(#pawn-clip)", "data-mood": player.id, preserveAspectRatio: "xMidYMax meet" })));
      }
      pawn.ring.setAttribute("opacity", player.id === store.view.turn ? 1 : 0);
      const place = `translate(${spot[0]}px, ${spot[1]}px)`;
      if (pawn.place !== place) {
        this._walk(pawn, player.position, place, spaces.length, columns, rows);
        pawn.place = place;
        pawn.at = player.position;
      }
    }
    for (const [id, pawn] of this._pawns) {
      if (playing.has(id)) continue;
      pawn.el.remove();
      this._pawns.delete(id);
    }
    // Whoever has the turn stands in front of the others.
    const front = this._pawns.get(store.view.turn);
    for (const pawn of this._pawns.values()) if (!pawn.el.isConnected) this._pawnLayer.append(pawn.el);
    if (front && this._pawnLayer.lastChild !== front.el) {
      const moving = front.el.getAnimations?.()[0];
      if (!moving) this._pawnLayer.append(front.el);
    }
  }

  /** Space by space, hopping, like on the big table. A long way is a single glide. */
  _walk(pawn, to, place, count, columns, rows) {
    const from = pawn.place;
    pawn.el.style.transform = place;
    if (!from || prefersStillness() || !pawn.el.animate) return;
    const ahead = (to - pawn.at + count) % count;
    const frames = [{ transform: from }];
    if (ahead > 0 && ahead <= 12) {
      for (let step = 1; step <= ahead; step++) {
        const [col, line] = cellOf((pawn.at + step) % count, columns, rows);
        const [x, y] = [(col + 0.5) * CELL, (line + 0.5) * CELL];
        const [oldCol, oldLine] = cellOf((pawn.at + step - 1) % count, columns, rows);
        frames.push({ transform: `translate(${((oldCol + 0.5) * CELL + x) / 2}px, ${((oldLine + 0.5) * CELL + y) / 2 - 20}px)` });
        frames.push({ transform: step === ahead ? place : `translate(${x}px, ${y}px)` });
      }
    } else {
      frames.push({ transform: place });
    }
    pawn.el.animate(frames, { duration: Math.max(300, (frames.length - 1) * STEP_MS / 2), easing: frames.length > 2 ? "linear" : "ease-in-out" });
  }

  _showDice() {
    const dice = this._store.view.last_dice;
    if (!dice) {
      patch(this.dice, h("span", { class: "dice-none" }, "Dados"));
      return;
    }
    const [a, b] = dice;
    patch(this.dice, die(a), die(b), h("strong", { "aria-label": `Dados: ${a} e ${b}, soma ${a + b}` }, a + b), a === b ? h("span", { class: "stamp" }, "Dupla!") : null);
  }

  // --- Camera ---

  _fitScale() {
    return Math.min(this._stage.w / (this._size.w + RIM * 2 + 8), this._stage.h / (this._size.h + RIM * 2 + 8));
  }

  _fit() {
    if (!this._size) return;
    this._isFit = true;
    this._camera = { x: this._size.w / 2 + 3, y: this._size.h / 2 + 3, k: this._fitScale() };
    this._look();
  }

  _showAll() {
    if (!this._size) return;
    this._setFollowing(false);
    this._isFit = true;
    this._glideTo({ x: this._size.w / 2 + 3, y: this._size.h / 2 + 3, k: this._fitScale() });
  }

  _zoomBy(factor) {
    if (!this._size) return;
    this._takeCamera();
    this._camera.k *= factor;
    this._look();
  }

  _goToTurn() {
    const player = this._store.playerState(this._store.view?.turn);
    if (!player || !this._size) return;
    this._setFollowing(true);
    this.follow(player.position);
  }

  /** From now on the camera is where the person puts it, until they ask to follow again. */
  _takeCamera() {
    this._cancelGlide();
    this._setFollowing(false);
    this._isFit = false;
  }

  _cancelGlide() {
    cancelAnimationFrame(this._glideFrame);
    this._glideFrame = 0;
  }

  _glideTo(target) {
    this._cancelGlide();
    if (prefersStillness()) {
      this._camera = target;
      this._look();
      return;
    }
    const from = { ...this._camera };
    let start = null;
    const step = (now) => {
      start ??= now;
      const part = Math.min(1, (now - start) / GLIDE_MS);
      const ease = 1 - (1 - part) ** 3;
      this._camera = { x: from.x + (target.x - from.x) * ease, y: from.y + (target.y - from.y) * ease, k: from.k * (target.k / from.k) ** ease };
      this._look();
      this._glideFrame = part < 1 ? requestAnimationFrame(step) : 0;
    };
    this._glideFrame = requestAnimationFrame(step);
  }

  /** Keeps the camera on the board and asks for one new frame, however many events come. */
  _look() {
    if (!this._svg || this._stage.w < 1 || this._stage.h < 1) return;
    const camera = this._camera;
    const least = this._fitScale();
    camera.k = Math.min(least * MOST_ZOOM, Math.max(least, camera.k));
    const hold = (value, size, seen, rest) => {
      const half = seen / 2;
      return seen >= size + RIM * 2 ? rest : Math.min(size + RIM - half, Math.max(half - RIM, value));
    };
    const [seenW, seenH] = [this._stage.w / camera.k, this._stage.h / camera.k];
    const above = Math.min((seenH - this._size.h) / 2, HEADROOM_PX / camera.k);
    camera.x = hold(camera.x, this._size.w, seenW, this._size.w / 2 + 3);
    camera.y = hold(camera.y, this._size.h, seenH, seenH / 2 - above);
    if (this._frame) return;
    this._frame = requestAnimationFrame(() => {
      this._frame = 0;
      const { x, y, k } = this._camera;
      const [w, tall] = [this._stage.w / k, this._stage.h / k];
      this._svg.setAttribute("viewBox", `${x - w / 2} ${y - tall / 2} ${w} ${tall}`);
      this._svg.classList.toggle("is-far", CELL * k < FAR_CELL_PX);
    });
  }

  // --- Fingers ---

  _listen(svg) {
    const spots = this._pointers;
    /** Where the gesture began: middle of the fingers, how far apart, and the camera. */
    let origin = null;
    const begin = () => {
      const points = [...spots.values()];
      origin = { ...this._grip(points), camera: { ...this._camera } };
    };
    svg.addEventListener("pointerdown", (ev) => {
      if (ev.pointerType === "mouse" && ev.button !== 0) return;
      if (spots.size === 0) this._isGesture = false;
      if (spots.size >= 2) return;
      spots.set(ev.pointerId, { x: ev.clientX, y: ev.clientY });
      if (spots.size === 2) {
        this._isGesture = true;
        this._takeCamera();
      }
      begin();
    });
    svg.addEventListener("pointermove", (ev) => {
      if (!spots.has(ev.pointerId)) return;
      spots.set(ev.pointerId, { x: ev.clientX, y: ev.clientY });
      const now = this._grip([...spots.values()]);
      if (!this._isGesture) {
        if (Math.hypot(now.x - origin.x, now.y - origin.y) < TAP_SLOP) return;
        this._isGesture = true;
        this._takeCamera();
        svg.setPointerCapture?.(ev.pointerId);
      }
      const { camera } = origin;
      const least = this._fitScale();
      const k = Math.min(least * MOST_ZOOM, Math.max(least, camera.k * (origin.apart > 0 && now.apart > 0 ? now.apart / origin.apart : 1)));
      const box = svg.getBoundingClientRect();
      const [midX, midY] = [box.left + box.width / 2, box.top + box.height / 2];
      // What was between the fingers stays between the fingers.
      this._camera = {
        x: camera.x + (origin.x - midX) / camera.k - (now.x - midX) / k,
        y: camera.y + (origin.y - midY) / camera.k - (now.y - midY) / k,
        k,
      };
      this._isFit = k <= least * 1.01;
      this._look();
    });
    const lift = (ev) => {
      if (!spots.delete(ev.pointerId)) return;
      if (spots.size) begin();
    };
    svg.addEventListener("pointerup", lift);
    svg.addEventListener("pointercancel", lift);
    svg.addEventListener("lostpointercapture", lift);
    svg.addEventListener("wheel", (ev) => {
      ev.preventDefault();
      this._zoomBy(ev.deltaY < 0 ? 1.15 : 0.87);
    }, { passive: false });
    // Safari zooms the whole page unless it is told not to.
    svg.addEventListener("gesturestart", (ev) => ev.preventDefault());
    svg.addEventListener("click", (ev) => {
      if (this._isGesture) return;
      const space = this._spaceAt(ev.clientX, ev.clientY);
      if (space !== null) this._onSelectSpace(space);
    });
  }

  _grip(points) {
    const [a, b = a] = points;
    return { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2, apart: Math.hypot(a.x - b.x, a.y - b.y) };
  }

  /** The space under a finger, or the nearest one when the spaces are smaller than the finger. */
  _spaceAt(clientX, clientY) {
    const box = this._svg.getBoundingClientRect();
    const { x, y, k } = this._camera;
    const at = [x + (clientX - box.left - box.width / 2) / k, y + (clientY - box.top - box.height / 2) / k];
    const { columns, rows, spaces } = this._store.matchStart.board;
    let best = null;
    let least = Math.max(0, FINGER_PX / k - CELL / 2);
    for (let index = 0; index < spaces.length; index++) {
      const [col, line] = cellOf(index, columns, rows);
      const away = Math.max(col * CELL - at[0], at[0] - (col + 1) * CELL, line * CELL - at[1], at[1] - (line + 1) * CELL, 0);
      if (away <= least) {
        if (away === 0) return index;
        best = index;
        least = away;
      }
    }
    return best;
  }
}
