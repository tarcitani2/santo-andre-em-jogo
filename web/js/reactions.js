// Living faces: public events become a feeling, and the feeling picks one of the six pictures.
// Mirror of client/scripts/actor/acting.gd and hud/director.gd. Never shows a secret.

const FEELS_MS = 4_000;
const THINKS_AFTER_MS = 8_000;
const TEASES_AFTER_MS = 17_000;

/** Paying less than this does not change anybody's face (R$ 100 mil). */
const HEAVY_CENTS = 10_000_000;

/** The space under that person says exactly this amount: it is a tax, not a card. */
function isTax(event, store) {
  const space = store.spaceData(store.playerState(event.player)?.position);
  return space?.kind === "tax" && space.amount === event.amount;
}

/** Who stars in an event, with which face, and whether it stops the table with a cut-in. */
export function beatsOf(event, store, before) {
  const beats = [];
  const add = (player, pose, big, title) => {
    if (player !== null && player !== undefined) beats.push({ player, pose, big, title });
  };
  const dealOf = (id) =>
    (before?.negotiations || []).find((n) => n.id === id) || (store.view?.negotiations || []).find((n) => n.id === id);
  const targetOf = () => event.target_player ?? store.propertyView(event.target_property)?.owner;

  switch (event.event) {
    case "offer_published":
      add(event.owner, "wary", false, "recebeu proposta");
      break;
    case "rival_offer": {
      const last = dealOf(event.negotiation)?.offers?.at(-1)?.buyer;
      // Whoever lost the lead has the clock running and an answer to give: no scene for them.
      add(event.buyer, "smug", last !== store.me, "cobriu a oferta");
      if (last !== event.buyer) add(last, "loss", false, "perdeu a dianteira");
      break;
    }
    case "deal_closed":
      add(event.buyer, "smug", true, "fechou negócio");
      add(event.owner, "smug", false, "vendeu");
      break;
    case "negotiation_closed": {
      const deal = dealOf(event.negotiation);
      if (event.reason === "refused" || event.reason === "owner_kept") add(deal?.owner, "smug", event.reason === "owner_kept", "não vende");
      if (event.reason === "refused") add(deal?.offers?.[0]?.buyer, "loss", false, "levou um não");
      break;
    }
    case "property_bought":
      add(event.player, "smug", false, "comprou do banco");
      break;
    case "gift_opened":
      add(event.player, event.gift?.type === "coal" ? "loss" : "smug", false, "abriu um presente");
      break;
    case "fare_rolled":
      add(event.player, "loss", false, "paga a tarifa");
      add(event.owner, "smug", false, "recebe a tarifa");
      break;
    case "obligation_paid":
      if (event.creditor === null && isTax(event, store)) add(event.player, "rage", true, "caiu no imposto");
      else if (event.amount >= HEAVY_CENTS) add(event.player, "loss", false, "pagou");
      add(event.creditor, "smug", false, "recebeu");
      break;
    case "deal_owed":
    case "obligation_pending":
      add(event.player, "wary", true, event.event === "deal_owed" ? "ofereceu e não tinha" : "não tem como pagar");
      break;
    case "debt_forgiven":
      add(event.debtor, "smug", false, "respirou");
      break;
    case "attack_opened":
      add(event.by, "smug", true, "jogou sabotagem");
      add(targetOf(), "shock", false, "foi atacado");
      break;
    case "attack_blocked":
      add(event.by, "smug", true, "anulou tudo");
      break;
    case "attack_landed":
      // Whoever was arrested had this scene when the card was played.
      add(targetOf(), "rage", event.code !== "denuncia_anonima", "levou em cheio");
      break;
    case "sent_to_jail":
      add(event.player, "shock", true, "vai para a prisão");
      break;
    case "released_from_jail":
      add(event.player, "smug", false, "está na rua");
      break;
    case "building_raised":
      add(event.player, "smug", false, "ergueu uma obra");
      break;
    case "foreclosed":
      add(event.debtor, "shock", true, "perdeu a garantia");
      break;
    case "player_bankrupt":
      add(event.player, "loss", true, "faliu");
      break;
    case "match_finished":
      add(event.winner, "smug", false, "venceu");
      break;
    default:
      break;
  }
  return beats;
}

/** Keeps each feeling for some seconds, straight on the pictures already on the screen. */
export class Moods {
  constructor(store) {
    this._store = store;
    this._poses = new Map();
    this._timers = new Map();
    this._idle = [];
  }

  pose(player) {
    return this._poses.get(player) || "calm";
  }

  feel(player, pose, ms = FEELS_MS) {
    window.clearTimeout(this._timers.get(player));
    this._poses.set(player, pose);
    this._timers.set(player, window.setTimeout(() => {
      this._poses.delete(player);
      this._paint(player);
    }, ms));
    this._paint(player);
  }

  clear() {
    for (const timer of [...this._timers.values(), ...this._idle]) window.clearTimeout(timer);
    this._timers.clear();
    this._poses.clear();
    this._idle = [];
  }

  /** The table moved: whoever has the turn starts to think again, and later a rival teases. */
  wake() {
    this._idle.forEach((timer) => window.clearTimeout(timer));
    const { view, room } = this._store;
    this._idle = [];
    if (!view || view.phase.kind === "finished" || room?.pause) return;
    const present = view.players.filter((p) => !p.bankrupt && p.id !== view.turn && !this._store.isAway(p.id));
    const rival = present[view.round % Math.max(1, present.length)];
    this._idle = [window.setTimeout(() => this.feel(view.turn, "wary"), THINKS_AFTER_MS)];
    if (rival) {
      this._idle.push(window.setTimeout(() => {
        this.feel(rival.id, "smug");
        this.feel(view.turn, "rage");
      }, TEASES_AFTER_MS));
    }
  }

  /** Fetches the faces of the table ahead of time, a few at a time. */
  preload() {
    const urls = (this._store.room?.members || []).flatMap((m) =>
      this._store.catalog.cast.reactions.map((pose) => this._store.portraitUrl(m.character, pose)));
    const next = () => {
      for (const url of urls.splice(0, 4)) new Image().src = url;
      if (urls.length) window.setTimeout(next, 250);
    };
    window.setTimeout(next, 1_500);
  }

  _paint(player) {
    const url = this._store.playerPortrait(player);
    for (const node of document.querySelectorAll(`[data-mood="${Number(player)}"]`)) {
      node.setAttribute(node.localName === "image" ? "href" : "src", url);
    }
  }
}
