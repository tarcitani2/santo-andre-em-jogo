// Mirror of client/scripts/net/orders.gd. Sends only player intentions.

export function bundle({
  cash = 0,
  properties = [],
  cards = [],
  loans = [],
  passes = [],
  shares = [],
} = {}) {
  return { cash, properties, cards, loans, passes, shares };
}

export function terms(gives, receives) {
  return { gives, receives };
}

export class Orders {
  constructor(net) {
    this._net = net;
  }

  _play(command) {
    this._net.sendRoom({ kind: "play", command });
  }

  _room(command) {
    this._net.sendRoom(command);
  }

  // --- Turn ---
  roll() { this._play({ action: "roll_dice" }); }
  buy() { this._play({ action: "buy_property" }); }
  decline() { this._play({ action: "decline_purchase" }); }
  pay() { this._play({ action: "pay_debt" }); }
  goBankrupt() { this._play({ action: "declare_bankruptcy" }); }
  endTurn() { this._play({ action: "end_turn" }); }

  // --- Works ---
  build(property, kind) {
    this._play({ action: "build", property, kind });
  }
  sellBuilding(property) {
    this._play({ action: "sell_building", property });
  }
  sellToBank(property) {
    this._play({ action: "sell_property", property });
  }
  requestPermit(property, neighbor, fee, passage = null) {
    this._play({ action: "request_permit", property, neighbor, fee, pass: passage });
  }
  answerPermit(request, accept) {
    this._play({ action: "answer_permit", request, accept });
  }

  // --- Deals ---
  publishOffer(owner, deal) {
    this._play({ action: "publish_offer", owner, terms: deal });
  }
  counterOffer(negotiation, deal) {
    this._play({
      action: "counter_offer",
      negotiation: negotiation.id,
      version: negotiation.offers[0].version,
      terms: deal,
    });
  }
  acceptOffer(negotiation) {
    this._play({
      action: "accept_offer",
      negotiation: negotiation.id,
      version: negotiation.offers[0].version,
    });
  }
  closeOffer(negotiation) {
    this._play({ action: "close_offer", negotiation: negotiation.id });
  }
  intervene(negotiation, deal) {
    this._play({ action: "intervene", negotiation: negotiation.id, terms: deal });
  }
  chooseOffer(negotiation, offer) {
    this._play({
      action: "choose_offer",
      negotiation: negotiation.id,
      offer: offer.id,
      version: offer.version,
    });
  }
  keepProperty(negotiation) {
    this._play({ action: "keep_property", negotiation: negotiation.id });
  }
  publishSale(deal) {
    this._play({ action: "publish_sale", terms: deal });
  }
  acceptSale(listing) {
    this._play({ action: "accept_sale", listing });
  }
  withdrawSale(listing) {
    this._play({ action: "withdraw_sale", listing });
  }

  // --- Credit ---
  borrow(amount, installments) {
    this._play({ action: "borrow", amount, installments });
  }
  payAhead(loan, installments) {
    this._play({ action: "pay_ahead", loan, installments });
  }
  proposeLoan(lender, borrower, principal, installments, installment, collateral = null) {
    this._play({
      action: "propose_loan",
      lender,
      borrower,
      principal,
      installments,
      installment,
      collateral,
    });
  }
  answerLoan(proposal, accept) {
    this._play({ action: "answer_loan", proposal, accept });
  }
  withdrawLoan(proposal) {
    this._play({ action: "withdraw_loan", proposal });
  }
  foreclose() { this._play({ action: "foreclose" }); }
  forgiveDebt(amount) { this._play({ action: "forgive_debt", amount }); }
  proposeInstallments(installments) {
    this._play({ action: "propose_installments", installments });
  }
  answerInstallments(accept) {
    this._play({ action: "answer_installments", accept });
  }

  // --- Prison and cards ---
  payBail(player) {
    this._play({ action: "pay_bail", player });
  }
  playCard(card, targetProperty = null, targetPlayer = null) {
    this._play({
      action: "play_card",
      card,
      target_property: targetProperty,
      target_player: targetPlayer,
    });
  }
  useDefense(card) {
    this._play({ action: "use_defense", card });
  }
  discard(card) {
    this._play({ action: "discard_card", card });
  }

  // --- Room ---
  setReady(ready) { this._room({ kind: "set_ready", ready }); }
  setCharacter(character) { this._room({ kind: "set_character", character }); }
  setGoals(minutes, netWorth, neighborhoods) {
    this._room({
      kind: "set_goals",
      goals: {
        time_limit_ms: minutes > 0 ? minutes * 60_000 : null,
        net_worth: netWorth > 0 ? netWorth : null,
        neighborhoods: neighborhoods > 0 ? neighborhoods : null,
      },
    });
  }
  startMatch() { this._room({ kind: "start_match" }); }
  voteSkip(skip) { this._room({ kind: "vote_skip", skip }); }
  kick(player) { this._room({ kind: "kick", player }); }
  goOn() { this._room({ kind: "go_on" }); }
  voteRemoval(player, remove) { this._room({ kind: "vote_removal", player, remove }); }
  leave() { this._room({ kind: "leave" }); }
}
