// Mirror of client/scripts/text/event_text.gd in Portuguese.

import { shortMoney } from "./money.js";

function describeGift(inside, store) {
  switch (inside.type) {
    case "cash": return shortMoney(inside.amount);
    case "works": return `obra nível ${inside.level} em ${store.propertyShort(inside.property)}`;
    case "rents": return `${inside.visits} aluguéis por conta do banco`;
    case "card": return "uma carta para a mão";
    case "coal": return `carvão, e uma conta de ${shortMoney(inside.amount)}`;
    default: return `a chave de ${store.propertyShort(inside.property)}`;
  }
}

function describeRelease(event, store, who) {
  switch (event.reason) {
    case "dice": return `${who} tirou dupla e saiu da prisão.`;
    case "card": return `${who} saiu com habeas corpus.`;
    case "blocked": return `${who} voltou para onde estava.`;
    case "time": return `O prazo acabou: ${who} sai e deve a fiança.`;
    default: {
      const payer = event.paid_by;
      if (payer === null || payer === undefined || payer === event.player) {
        return `${who} pagou a própria fiança.`;
      }
      return `${store.playerName(payer)} pagou a fiança de ${who}.`;
    }
  }
}

function describeTarget(event, store) {
  if (event.target_property !== null && event.target_property !== undefined) {
    return store.propertyShort(event.target_property);
  }
  return store.playerName(event.target_player);
}

export function describeEvent(event, store) {
  const who = store.playerName(event.player);
  const money = () => shortMoney(event.amount);

  switch (event.event) {
    case "dice_rolled": {
      const [d1, d2] = event.dice;
      if (event.from === event.to) return `${who} tirou ${d1} e ${d2}.`;
      return `${who} tirou ${d1} e ${d2} e parou em ${store.spaceName(event.to)}.`;
    }
    case "player_moved":
      return `${who} foi parar em ${store.spaceName(event.to)}.`;
    case "salary_paid":
      return `${who} completou a volta e recebeu ${money()}.`;
    case "refund_paid":
      return `${who} recebeu ${money()} de restituição.`;
    case "property_bought":
      return `${who} comprou ${store.propertyShort(event.property)} por ${shortMoney(event.price)}.`;
    case "purchase_declined":
      return `${who} deixou ${store.propertyShort(event.property)} com o banco.`;
    case "fare_rolled": {
      const [d1, d2] = event.dice;
      return `${who} tirou ${d1 + d2} na ${store.propertyShort(event.property)}: tarifa de ${money()} para ${store.nameOf(event.owner)}.`;
    }
    case "obligation_paid":
      return `${who} pagou ${money()} para ${store.nameOf(event.creditor)}.`;
    case "obligation_pending":
      return `${who} deve ${money()} para ${store.nameOf(event.creditor)} e precisa levantar dinheiro.`;
    case "player_bankrupt":
      return `${who} faliu. O banco ficou com tudo e vai vender para pagar as dívidas.`;
    case "estate_paid":
      return `O banco vendeu o que era de ${who} e pagou ${money()} para ${store.nameOf(event.creditor)}.`;
    case "player_removed":
      return `${who} saiu da mesa. O que tinha voltou para o banco.`;
    case "player_joined":
      return `${who} chegou no meio da partida e já entrou na roda.`;
    case "turn_skipped":
      return `A mesa pulou a vez de ${who}, que demorou demais.`;
    case "match_finished":
      return `${store.playerName(event.winner)} venceu a partida!`;
    case "city_event": {
      const card = store.cardInfo(event.code);
      return `${card.title}! ${card.rule}`;
    }
    case "city_event_ended":
      return `${store.cardInfo(event.code).title} acabou.`;
    case "gift_train_arrived":
      return `O Trem de Natal passou e deixou ${event.gifts.length} presentes no tabuleiro!`;
    case "gift_opened":
      return `${who} abriu um presente: ${describeGift(event.gift, store)}.`;
    case "gift_train_left": {
      const names = (event.consoled || []).map((id) => store.playerName(id));
      if (names.length === 0) return "O Trem de Natal foi embora. Todo mundo ganhou alguma coisa.";
      return `O Trem de Natal foi embora. Panetone e ${money()} para quem ficou sem: ${names.join(", ")}.`;
    }
    case "rent_covered":
      return `O banco pagou os ${money()} que ${who} devia em ${store.propertyShort(event.property)}.`;
    case "deal_owed":
      return `${who} ofereceu mais do que tinha. O negócio vale, e agora deve ${money()} para ${store.nameOf(event.creditor)}.`;
    case "offer_published":
      return `${store.playerName(event.buyer)} fez uma proposta para ${store.playerName(event.owner)}.`;
    case "offer_countered":
      return `${store.playerName(event.by)} fez uma contraproposta.`;
    case "window_opened":
      return `${store.playerName(event.by)} pré-aceitou. Alguém paga mais?`;
    case "rival_offer":
      return `${store.playerName(event.buyer)} entrou na disputa.`;
    case "offer_expired":
      return `A oferta de ${store.playerName(event.buyer)} perdeu a validade.`;
    case "decision_pending":
      return `Tempo esgotado. ${store.playerName(event.owner)} escolhe.`;
    case "deal_closed":
      return `Negócio fechado: ${store.playerName(event.buyer)} ficou com ${store.propertyNames(event.terms?.receives?.properties)}.`;
    case "negotiation_closed": {
      const reasons = {
        refused: "Proposta recusada.",
        withdrawn: "Proposta retirada.",
        owner_kept: "O dono desistiu de vender.",
      };
      return reasons[event.reason] || "A negociação caiu: as condições mudaram.";
    }
    case "sale_published": {
      const sale = (store.view?.sales || []).find((s) => s.id === event.listing);
      const what = sale ? store.propertyNames(sale.terms?.receives?.properties) : "uma rua";
      return `${store.playerName(event.owner)} anunciou ${what}.`;
    }
    case "rent_waived":
      return `${who} passou de graça por ${store.propertyShort(event.property)}.`;
    case "share_paid":
      return `${store.playerName(event.partner)} recebeu ${money()} como sócio de ${store.propertyShort(event.property)}.`;
    case "building_raised":
      return `${who} ergueu obra nível ${event.level} em ${store.propertyShort(event.property)}.`;
    case "building_sold":
      return `${who} vendeu um nível da obra em ${store.propertyShort(event.property)}.`;
    case "property_sold_to_bank":
      return `${who} vendeu ${store.propertyShort(event.property)} ao banco por ${shortMoney(event.price)}.`;
    case "permit_requested":
      return `${store.playerName(event.from)} pediu licença para construir em ${store.propertyShort(event.property)}.`;
    case "permit_answered":
      return `${store.playerName(event.by)} ${event.accepted ? "liberou" : "negou"} a obra em ${store.propertyShort(event.property)}.`;
    case "bank_loan_taken":
      return `${who} pegou dinheiro com o banco.`;
    case "loan_paid_ahead":
      return event.settled
        ? `${who} quitou a dívida com ${store.nameOf(event.creditor)}.`
        : `${who} adiantou parcelas para ${store.nameOf(event.creditor)}.`;
    case "loan_proposed":
      return `${store.nameOf(event.lender)} e ${store.playerName(event.borrower)} estão conversando sobre dinheiro.`;
    case "loan_refused":
      return "Empréstimo recusado.";
    case "loan_signed":
      return `${store.nameOf(event.lender)} emprestou dinheiro para ${store.playerName(event.borrower)}.`;
    case "installment_late":
      return `${who} atrasou uma parcela.`;
    case "foreclosed":
      return `${store.playerName(event.debtor)} perdeu ${store.propertyShort(event.property)}, que estava em garantia.`;
    case "debt_forgiven":
      return `${store.nameOf(event.creditor)} perdoou ${money()} de ${store.playerName(event.debtor)}.`;
    case "installments_agreed":
      return `${store.nameOf(event.creditor)} aceitou receber de ${store.playerName(event.debtor)} em parcelas.`;
    case "card_drawn":
      return event.code == null
        ? `${who} guardou uma carta.`
        : `${who} tirou ${store.cardInfo(event.code).title}.`;
    case "attack_opened":
      return `${store.playerName(event.by)} jogou ${store.cardInfo(event.code).title} em ${describeTarget(event, store)}!`;
    case "attack_blocked":
      return `${store.playerName(event.by)} bloqueou a sabotagem!`;
    case "attack_landed":
      return `${store.cardInfo(event.code).title} pegou em ${describeTarget(event, store)}.`;
    case "attack_failed":
      return `A sabotagem de ${store.playerName(event.by)} não pegou em ninguém.`;
    case "card_effect":
      return `${who} usou ${store.cardInfo(event.code).title}.`;
    case "sent_to_jail":
      return `${who} foi para a prisão.`;
    case "released_from_jail":
      return describeRelease(event, store, who);
    default:
      return "";
  }
}
