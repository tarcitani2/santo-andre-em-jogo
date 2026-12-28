// Central client state and catalog lookups (mirrors MatchData + Cast + Cards).

import { countdownSpan } from "./dom.js";
import { describeEvent } from "./events_text.js";
import { formatBps, formatMoney, shortMoney } from "./money.js";
import { Moods, beatsOf } from "./reactions.js";

const PREFS_KEY = "sa_mobile_prefs_v1";
const MAX_FEED = 120;

export const WORKS_NAMES = {
  residential: "Residencial",
  commercial: "Comercial",
  industrial: "Industrial",
  entertainment: "Lazer",
};

export const WORKS_ICONS = {
  residential: "home",
  commercial: "mall",
  industrial: "factory",
  entertainment: "party",
};

export const WORKS_SHORT = {
  residential: "R",
  commercial: "C",
  industrial: "I",
  entertainment: "L",
};

export const WEATHER_LABELS = {
  clear: "Tempo firme",
  rain: "Chuva",
  storm: "Temporal",
  fog: "Neblina",
  blackout: "Apagão",
};

/** The other kinds of weather have an icon with their own name. */
export const WEATHER_ICONS = { blackout: "bulb_off" };

/** Mirror of `CreditDialog.TIERS`. The server only sends the code. */
export const TIER_NAMES = { bad: "Sujo", regular: "Regular", good: "Bom", great: "Ótimo" };

export const FINISH_REASONS = {
  last_standing: "Foi quem sobrou na mesa.",
  time_up: "Tinha o maior patrimônio quando o tempo acabou.",
  net_worth: "Chegou primeiro à meta de patrimônio.",
  neighborhoods: "Completou primeiro os bairros da meta.",
};

export class Store {
  constructor() {
    this.catalog = { messages: {}, cast: { secret_from: 13, reactions: ["calm"], people: [] }, cards: { families: {}, cards: {} }, seasons: {} };
    this.screen = "join"; // "join" | "lobby" | "match"
    this.me = null;
    this.room = null;
    this.matchStart = null;
    this.view = null;
    /** When the clocks of the view and of the room were right, and since when they stand still. */
    this.viewAt = Date.now();
    this.roomAt = Date.now();
    this.frozenAt = null;
    this.feed = [];
    /** Lines of the history that arrived since somebody last opened it. */
    this.unread = 0;
    this.result = null;
    this.moods = new Moods(this);
    this.activeTab = "mesa"; // "mesa" | "hand" | "deals" | "players"
    this.selectedSpace = null;
    this.reconnecting = false;
    this.statusText = "";
    this.prefs = this._loadPrefs();
    this._listeners = new Set();
  }

  async loadCatalogs() {
    const fetchJson = async (url) => {
      const response = await fetch(url, { cache: "no-cache" });
      if (!response.ok) throw new Error(`Falha ao carregar ${url}`);
      return response.json();
    };
    const [messages, cast, cards, seasons] = await Promise.all([
      fetchJson("/data/messages.json"),
      fetchJson("/data/cast.json"),
      fetchJson("/data/cards.json"),
      fetchJson("/data/seasons.json"),
    ]);
    this.catalog = { messages, cast, cards, seasons };
  }

  subscribe(listener) {
    this._listeners.add(listener);
    return () => this._listeners.delete(listener);
  }

  emit() {
    for (const listener of this._listeners) listener();
  }

  savePrefs(patch) {
    Object.assign(this.prefs, patch);
    try {
      window.localStorage.setItem(PREFS_KEY, JSON.stringify(this.prefs));
    } catch {
      // Ignore storage failures.
    }
  }

  _loadPrefs() {
    try {
      const parsed = JSON.parse(window.localStorage.getItem(PREFS_KEY) || "{}");
      return {
        name: typeof parsed.name === "string" ? parsed.name : "",
        character: Number.isInteger(parsed.character) ? parsed.character : 0,
        secret: Boolean(parsed.secret),
      };
    } catch {
      return { name: "", character: 0, secret: false };
    }
  }

  onWelcome(msg) {
    this.reconnecting = false;
    this.statusText = "";
    // Back from a locked screen: same table, so the tab and the history stay where they were.
    const isBack = this.screen === "match" && this.me === msg.me && msg.current_match && !this.result;
    this.me = msg.me;
    this._setRoom(msg.room);
    const myMember = this.member(this.me);
    if (myMember) {
      this.savePrefs({ character: myMember.character });
    }
    if (isBack) {
      this.matchStart = msg.current_match;
      this._setView(msg.current_match.view);
      this.emit();
    } else if (msg.current_match) {
      this.onMatchStarted(msg.current_match);
    } else {
      this.screen = "lobby";
      this.emit();
    }
  }

  _setRoom(room) {
    const now = Date.now();
    if (room.pause && this.frozenAt === null) {
      this.frozenAt = now;
    } else if (!room.pause && this.frozenAt !== null) {
      this.viewAt += now - this.frozenAt;
      this.frozenAt = null;
    }
    this.room = room;
    this.roomAt = now;
  }

  _setView(view) {
    this.view = view;
    this.viewAt = Date.now();
    if (this.frozenAt !== null) this.frozenAt = this.viewAt;
  }

  /** A clock of the match. It stands still while the match is paused. */
  matchClock(remainingMs, format = "clock") {
    return countdownSpan(this.viewAt + remainingMs, format, this.frozenAt);
  }

  onRoomChanged(room) {
    this._setRoom(room);
    if (room.stage === "lobby" && !this.result && this.screen === "match") {
      this.screen = "lobby";
    }
    this.emit();
  }

  onMatchStarted(start) {
    this.matchStart = start;
    this._setView(start.view);
    this.moods.clear();
    this.feed = [];
    this.unread = 0;
    this.result = null;
    this.screen = "match";
    this.activeTab = "mesa";
    this.emit();
  }

  onMatchUpdated(events, view) {
    const before = this.view;
    this._setView(view);
    for (const event of events) {
      for (const beat of beatsOf(event, this, before)) {
        this.moods.feel(beat.player, beat.pose);
      }
      const text = describeEvent(event, this);
      if (text) {
        this.feed.unshift({ text, kind: event.event, round: view.round });
        this.unread += 1;
      }
      if (event.event === "match_finished") {
        this.result = event;
      }
    }
    if (this.feed.length > MAX_FEED) {
      this.feed.length = MAX_FEED;
    }
    this.emit();
  }

  resetToJoin(reason = "") {
    this.reconnecting = false;
    this.screen = "join";
    this.me = null;
    this.room = null;
    this.matchStart = null;
    this.view = null;
    this.feed = [];
    this.result = null;
    this.selectedSpace = null;
    this.frozenAt = null;
    this.moods.clear();
    this.statusText = reason;
    this.emit();
  }

  // --- Lookups ---
  messageOf(code) {
    return this.catalog.messages[code] || `Algo deu errado (${code}).`;
  }

  person(charId) {
    const people = this.catalog.cast.people;
    return people[charId] || people[0] || { id: 0, slug: "operario", name: "Alguém", short: "Alguém", color: "#948a86" };
  }

  portraitUrl(charId, reaction = "calm") {
    const person = this.person(charId);
    return `/art/cast/${person.slug}/${reaction}.webp`;
  }

  member(playerId) {
    if (!this.room || !Array.isArray(this.room.members)) return null;
    return this.room.members.find((m) => m.id === playerId) || null;
  }

  isHost() {
    return this.room !== null && this.room.host === this.me;
  }

  playerName(playerId) {
    const m = this.member(playerId);
    return m ? m.name : "Alguém";
  }

  nameOf(playerIdOrNull) {
    return playerIdOrNull === null || playerIdOrNull === undefined ? "o banco" : this.playerName(playerIdOrNull);
  }

  playerColor(playerId) {
    const m = this.member(playerId);
    return m ? this.person(m.character).color : "#948a86";
  }

  /** The face of the moment. Only public events change it. */
  playerPortrait(playerId, reaction = this.moods.pose(playerId)) {
    const m = this.member(playerId);
    return this.portraitUrl(m ? m.character : 0, reaction);
  }

  youOrName(playerId) {
    return playerId === this.me ? "Você" : this.playerName(playerId);
  }

  /** Who receives, as said to me. */
  toWhom(playerId) {
    return playerId === this.me ? "você" : this.nameOf(playerId);
  }

  /** The others, in the order in which they play after me. */
  rivals() {
    const all = this.view?.players || [];
    const mine = all.findIndex((p) => p.id === this.me);
    return all.slice(mine + 1).concat(all.slice(0, Math.max(0, mine)));
  }

  propertiesOf(playerId) {
    const list = [];
    (this.view?.properties || []).forEach((p, id) => {
      if (p.owner === playerId) list.push(id);
    });
    return list;
  }

  isJailed(playerId) {
    return (this.playerState(playerId)?.jailed ?? null) !== null;
  }

  isAway(playerId) {
    return this.member(playerId)?.connected === false;
  }

  /** My turn, at a moment when works, cards and sales to the bank are allowed. */
  mayManage() {
    return this.isMyTurn() && !this.room?.pause && ["awaiting_roll", "awaiting_end_turn"].includes(this.view.phase.kind);
  }

  negotiationAt(stage) {
    return (this.view?.negotiations || []).find((n) => n.stage?.stage === stage) || null;
  }

  /** What one side of a deal hands over, in words. */
  describeSide(bundle, shown = null) {
    const cards = [...(shown?.cards || []), ...(this.view?.my_cards || [])];
    const loans = [...(shown?.loans || []), ...(this.view?.my_loans || [])];
    const parts = [];
    if (bundle.cash > 0) parts.push(formatMoney(bundle.cash));
    for (const id of bundle.properties || []) parts.push(this.propertyShort(id));
    for (const id of bundle.cards || []) {
      const card = cards.find((c) => c.id === id);
      parts.push(card ? `carta ${this.cardInfo(card.code).title}` : "uma carta");
    }
    for (const id of bundle.loans || []) {
      const loan = loans.find((l) => l.id === id);
      parts.push(loan ? `crédito de ${loan.remaining}× ${shortMoney(loan.installment)} com ${this.playerName(loan.borrower)}` : "um crédito");
    }
    for (const p of bundle.passes || []) {
      parts.push(`${p.visits} visita${p.visits === 1 ? "" : "s"} grátis em ${this.propertyShort(p.property)}`);
    }
    for (const s of bundle.shares || []) parts.push(`${formatBps(s.bps)} do aluguel de ${this.propertyShort(s.property)}`);
    return parts;
  }

  isMyTurn() {
    return this.view !== null && this.view.turn === this.me;
  }

  playerState(playerId) {
    if (!this.view) return null;
    return this.view.players.find((p) => p.id === playerId) || null;
  }

  propertyView(propId) {
    if (!this.view) return null;
    return this.view.properties[propId] || null;
  }

  propertySpaceIndex(propId) {
    if (!this.matchStart) return -1;
    const val = this.matchStart.property_spaces[propId];
    return typeof val === "number" ? val : -1;
  }

  propertyAtSpace(spaceIdx) {
    if (!this.matchStart) return null;
    const idx = this.matchStart.property_spaces.indexOf(spaceIdx);
    return idx >= 0 ? idx : null;
  }

  spaceData(spaceIdx) {
    return this.matchStart?.board?.spaces?.[spaceIdx] || null;
  }

  spaceName(spaceIdx) {
    const s = this.spaceData(spaceIdx);
    return s ? s.name : "Casa";
  }

  propertyShort(propId) {
    const s = this.spaceData(this.propertySpaceIndex(propId));
    return s ? (s.short || s.name) : `Rua #${propId}`;
  }

  propertyNames(propIds) {
    if (!Array.isArray(propIds) || propIds.length === 0) return "nada";
    return propIds.map((id) => this.propertyShort(id)).join(", ");
  }

  isCompany(propId) {
    const s = this.spaceData(this.propertySpaceIndex(propId));
    return s ? s.kind === "company" : false;
  }

  neighborhoodOf(propId) {
    const s = this.spaceData(this.propertySpaceIndex(propId));
    if (!s || s.kind !== "street") return null;
    return this.matchStart.board.neighborhoods.find((n) => n.id === s.neighborhood) || null;
  }

  cardInfo(code) {
    return this.catalog.cards.cards[code] || {
      family: "luck",
      title: "Carta",
      rule: "Carta desconhecida nesta versão.",
      target: "none",
      cost: false,
      bet: false,
      defense_reaction: false,
    };
  }

  familyInfo(family) {
    return this.catalog.cards.families[family] || { name: "Carta", color: "#948a86", use: "" };
  }

  cardFitsStreet(code, propId) {
    if (this.isCompany(propId)) return false;
    const prop = this.propertyView(propId);
    if (!prop) return false;
    const target = this.cardInfo(code).target;
    if (target === "free_street") return prop.owner === null;
    if (target === "own_street") return prop.owner === this.me;
    if (target === "rival_street") return prop.owner !== null && prop.owner !== this.me;
    if (target === "rival_built_street") {
      return prop.owner !== null && prop.owner !== this.me && (prop.building?.level || 0) > 0;
    }
    return false;
  }

  cardFitsPlayer(code, playerId) {
    const p = this.playerState(playerId);
    if (!p || p.bankrupt) return false;
    const target = this.cardInfo(code).target;
    if (target === "jailed_player") return p.jailed !== null && p.jailed !== undefined;
    if (playerId === this.me) return false;
    if (target === "free_rival_player") return p.jailed === null || p.jailed === undefined;
    if (target === "rival_with_cards") return (p.cards || 0) > 0;
    if (target === "rival_player") return true;
    return false;
  }

  validTargetsForCard(code) {
    const target = this.cardInfo(code).target;
    if (["own_street", "free_street", "rival_street", "rival_built_street"].includes(target)) {
      const props = [];
      for (let id = 0; id < (this.view?.properties?.length || 0); id++) {
        if (this.cardFitsStreet(code, id)) props.push(id);
      }
      return { kind: "street", items: props };
    }
    if (["jailed_player", "free_rival_player", "rival_with_cards", "rival_player"].includes(target)) {
      const players = (this.view?.players || [])
        .filter((p) => this.cardFitsPlayer(code, p.id))
        .map((p) => p.id);
      return { kind: "player", items: players };
    }
    return { kind: "none", items: [] };
  }

  defenseCardsInHand() {
    if (!this.view) return [];
    return (this.view.my_cards || []).filter((c) => this.cardInfo(c.code).defense_reaction);
  }

  pendingDealsCount() {
    if (!this.view) return 0;
    let count = 0;
    for (const neg of this.view.negotiations || []) {
      if (neg.stage?.stage === "window") count += 1;
      else if (neg.stage?.stage === "open" && neg.stage.awaiting === this.me) count += 1;
      else if (neg.stage?.stage === "deciding" && neg.owner === this.me) count += 1;
    }
    for (const req of this.view.permit_requests || []) {
      if (this.propertyView(req.neighbor)?.owner === this.me) count += 1;
    }
    for (const lp of this.view.loan_proposals || []) {
      if (lp.by !== this.me && (lp.lender === this.me || lp.borrower === this.me)) count += 1;
    }
    return count;
  }

  pendingVotesCount() {
    if (!this.room) return 0;
    let count = 0;
    if (this.room.skip_vote && this.room.skip_vote.player !== this.me) count += 1;
    count += (this.room.removal_votes || []).filter((v) => v.player !== this.me).length;
    return count;
  }
}
