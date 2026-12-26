//! Players who like to buy, build and trade, and look for help before giving up. Some of what
//! they try is not allowed, on purpose.

use sa_contracts::{Bundle, Pass, Share, Stage, Terms};
use sa_domain::{BasisPoints, GameRng, Money, PlayerId, PropertyId};

use crate::{Debt, Game, GameCommand, Phase, WorksKind};

/// How a player thinks about money.
#[derive(Clone, Copy, Debug, Default)]
pub struct Mind {
    /// What it does not touch by choice. With nothing here it also borrows to buy.
    pub reserve: Money,
    /// Attempts in a row to pay the same debt.
    pub stuck: u32,
}

impl Mind {
    fn is_impulsive(self) -> bool {
        self.reserve.is_zero()
    }

    fn spendable(self, game: &Game, me: PlayerId) -> Money {
        let left = game.balance(me).checked_sub(self.reserve);
        left.unwrap_or(Money::ZERO)
    }
}

/// Attempts to raise money before declaring bankruptcy.
const PATIENCE: u32 = 60;

pub(super) fn pick(rng: &mut GameRng, count: usize) -> usize {
    usize::try_from(rng.below(count.max(1) as u64)).unwrap_or(0)
}

fn chance(rng: &mut GameRng, one_in: u64) -> bool {
    rng.below(one_in) == 0
}

/// A share of an amount, between two percentages.
fn between(rng: &mut GameRng, amount: Money, low: i32, high: i32) -> Money {
    let extra = i32::try_from(rng.below((high - low).unsigned_abs().into())).unwrap_or(0);
    amount
        .scale(BasisPoints((low + extra) * 100))
        .unwrap_or(Money::ZERO)
}

fn random<T: Copy>(rng: &mut GameRng, items: &[T]) -> Option<T> {
    items.get(pick(rng, items.len())).copied()
}

/// The longest term that the rules allow.
fn longest(game: &Game) -> u8 {
    game.content().rules.credit.max_installments
}

/// What someone does about what the others put on the table.
pub fn bot_answer(game: &Game, me: PlayerId, mind: Mind, rng: &mut GameRng) -> Option<GameCommand> {
    if !game.is_active(me) {
        return None;
    }
    if game.is_under_attack() {
        let cards = game.cards_of(me);
        let shield = cards
            .iter()
            .find(|card| matches!(card.code.as_str(), "chumbo_trocado" | "ta_no_papel"))?;
        return Some(GameCommand::UseDefense { card: shield.id });
    }
    answer_debtor(game, me, rng)
        .or_else(|| answer_offers(game, me, mind, rng))
        .or_else(|| answer_proposals(game, me, mind, rng))
}

fn answer_debtor(game: &Game, me: PlayerId, rng: &mut GameRng) -> Option<GameCommand> {
    let Phase::AwaitingPayment { debt } = game.phase() else {
        return None;
    };
    if debt.creditor != Some(me) {
        return None;
    }
    if debt.proposed_installments.is_some() {
        let accept = !chance(rng, 3);
        return Some(GameCommand::AnswerInstallments { accept });
    }
    if debt.loan.is_some() && chance(rng, 2) {
        // Refused when there is no collateral.
        return Some(GameCommand::Foreclose);
    }
    chance(rng, 30).then(|| GameCommand::ForgiveDebt {
        amount: between(rng, debt.amount, 10, 101),
    })
}

fn answer_offers(game: &Game, me: PlayerId, mind: Mind, rng: &mut GameRng) -> Option<GameCommand> {
    for item in game.negotiations() {
        let negotiation = item.id();
        match item.stage() {
            Stage::Open { awaiting } if awaiting == me => {
                let offer = item.opening()?;
                let version = offer.version;
                return Some(match rng.below(5) {
                    0 | 1 => GameCommand::CloseOffer { negotiation },
                    2 => {
                        let mut terms = offer.terms.clone();
                        terms.gives.cash = between(rng, terms.gives.cash, 80, 160);
                        GameCommand::CounterOffer {
                            negotiation,
                            version,
                            terms,
                        }
                    }
                    _ => GameCommand::AcceptOffer {
                        negotiation,
                        version,
                    },
                });
            }
            Stage::Window { .. } if me != item.owner() && chance(rng, 4) => {
                let mut terms = item.offers().last()?.terms.clone();
                let cash = between(rng, terms.gives.cash, 90, 140);
                if !mind.is_impulsive() && cash > mind.spendable(game, me) {
                    continue;
                }
                terms.gives = Bundle {
                    cash,
                    ..Bundle::default()
                };
                return Some(GameCommand::Intervene { negotiation, terms });
            }
            Stage::Deciding if me == item.owner() => {
                let offers: Vec<_> = item.offers().map(|it| (it.id, it.version)).collect();
                let (offer, version) = random(rng, &offers)?;
                return Some(if chance(rng, 10) {
                    GameCommand::KeepProperty { negotiation }
                } else {
                    GameCommand::ChooseOffer {
                        negotiation,
                        offer,
                        version,
                    }
                });
            }
            _ => {}
        }
    }
    None
}

fn answer_proposals(
    game: &Game,
    me: PlayerId,
    mind: Mind,
    rng: &mut GameRng,
) -> Option<GameCommand> {
    for item in game.permit_requests() {
        if game.owner_of(item.neighbor) == Some(me) {
            let accept = !chance(rng, 3);
            return Some(GameCommand::AnswerPermit {
                request: item.id,
                accept,
            });
        }
    }
    for item in game.loan_proposals() {
        if item.by != me && (item.lender == me || item.borrower == me) {
            let accept = chance(rng, 2);
            return Some(GameCommand::AnswerLoan {
                proposal: item.id,
                accept,
            });
        }
    }
    for sale in game.sale_views() {
        if sale.owner == me {
            if chance(rng, 60) {
                return Some(GameCommand::WithdrawSale { listing: sale.id });
            }
        } else if chance(rng, 3) && is_bargain(game, me, mind, &sale.terms) {
            return Some(GameCommand::AcceptSale { listing: sale.id });
        }
    }
    None
}

/// Affordable without going broke, and streets not much above the quote.
fn is_bargain(game: &Game, me: PlayerId, mind: Mind, terms: &Terms) -> bool {
    let price = terms.gives.cash;
    let streets = terms.receives.properties.iter();
    let worth: i64 = streets.map(|&id| game.quote(id).cents()).sum();
    let has_other_things = terms.receives.properties.is_empty();
    let affordable = price.cents() * 10 <= mind.spendable(game, me).cents() * 8;
    affordable && (has_other_things || price.cents() * 10 <= worth * 11)
}

/// Something new that someone puts on the table.
pub fn bot_offer(game: &Game, me: PlayerId, mind: Mind, rng: &mut GameRng) -> Option<GameCommand> {
    let cash = mind.spendable(game, me);
    let mine = game.owned_by(me);
    let others: Vec<PropertyId> = game
        .property_ids()
        .filter(|&id| game.owner_of(id).is_some_and(|owner| owner != me))
        .collect();
    match rng.below(12) {
        0..=4 => {
            let wanted = random(rng, &others)?;
            let owner = game.owner_of(wanted)?;
            let mut terms = Terms::default();
            terms.receives.properties.insert(wanted);
            terms.gives.cash = between(rng, game.quote(wanted), 70, 140).min(cash);
            decorate(game, me, &mut terms.gives, rng);
            Some(GameCommand::PublishOffer { owner, terms })
        }
        5 | 6 => {
            let terms = sale_terms(game, me, &mine, rng)?;
            Some(GameCommand::PublishSale { terms })
        }
        7 | 8 => {
            let property = random(rng, &mine)?;
            let missing: Vec<_> = game.missing_permits(me, property).collect();
            Some(GameCommand::RequestPermit {
                property,
                neighbor: random(rng, &missing)?,
                fee: between(rng, game.quote(property), 0, 10).min(cash),
                pass: chance(rng, 3).then_some(Pass {
                    property,
                    visits: 1,
                }),
            })
        }
        9 | 10 => {
            let other = PlayerId(u8::try_from(rng.below(8)).unwrap_or(0));
            let (lender, borrower) = if chance(rng, 2) {
                (me, other)
            } else {
                (other, me)
            };
            let principal = between(rng, cash, 5, 40);
            let installments = 1 + u8::try_from(rng.below(6)).unwrap_or(0);
            let total = between(rng, principal, 95, 130);
            // Friends, but most of them want a street as a guarantee.
            let collateral = random(rng, &game.owned_by(borrower)).filter(|_| !chance(rng, 4));
            Some(GameCommand::ProposeLoan {
                lender,
                borrower,
                principal,
                installments,
                installment: total.split(installments),
                collateral,
            })
        }
        11 if chance(rng, 3) => {
            let player = PlayerId(u8::try_from(rng.below(6)).unwrap_or(0));
            Some(GameCommand::PayBail { player })
        }
        _ => None,
    }
}

/// Sometimes adds a card, a pass or a share to what `me` gives.
fn decorate(game: &Game, me: PlayerId, bundle: &mut Bundle, rng: &mut GameRng) {
    let Some(property) = random(rng, &game.owned_by(me)) else {
        return;
    };
    match rng.below(12) {
        0 => bundle
            .cards
            .extend(game.cards_of(me).first().map(|card| card.id)),
        1 => {
            bundle.passes.insert(Pass {
                property,
                visits: 1 + u8::try_from(rng.below(3)).unwrap_or(0),
            });
        }
        2 => {
            bundle.shares.insert(Share {
                property,
                bps: 500 + u16::try_from(rng.below(3_000)).unwrap_or(0),
            });
        }
        3 => {
            let credits = game.loans_of(me);
            let credit = credits.iter().find(|loan| loan.lender == Some(me));
            bundle.loans.extend(credit.map(|loan| loan.id));
        }
        4 => {
            bundle.properties.insert(property);
        }
        _ => {}
    }
}

fn sale_terms(game: &Game, me: PlayerId, mine: &[PropertyId], rng: &mut GameRng) -> Option<Terms> {
    let mut terms = Terms::default();
    if chance(rng, 2) {
        let property = random(rng, mine)?;
        terms.receives.properties.insert(property);
        terms.gives.cash = between(rng, game.quote(property), 60, 130);
        if chance(rng, 4) {
            // Sells the street and keeps part of the rent.
            terms.gives.shares.insert(Share {
                property,
                bps: 2_000,
            });
        }
    } else {
        decorate(game, me, &mut terms.receives, rng);
        if terms.receives == Bundle::default() {
            return None;
        }
        terms.gives.cash = between(rng, game.content().rules.salary, 10, 200);
    }
    Some(terms)
}

/// The move of the player in turn.
pub fn bot_turn(game: &Game, mind: Mind, rng: &mut GameRng) -> Option<GameCommand> {
    let me = game.turn();
    match game.phase() {
        Phase::AwaitingPurchase { property } => Some(buy(game, me, property, mind, rng)),
        Phase::AwaitingPayment { debt } if game.balance(me) < debt.amount => {
            raise_money(game, me, debt, mind.stuck, rng)
        }
        Phase::AwaitingRoll | Phase::AwaitingEndTurn if chance(rng, 2) => {
            manage(game, me, mind, rng).or_else(|| game.autopilot(false))
        }
        _ => game.autopilot(false),
    }
}

fn buy(
    game: &Game,
    me: PlayerId,
    property: PropertyId,
    mind: Mind,
    rng: &mut GameRng,
) -> GameCommand {
    let (cash, price) = (mind.spendable(game, me), game.quote(property));
    if cash < price || chance(rng, 8) {
        let missing = price.checked_sub(cash).unwrap_or(Money::ZERO);
        let can_borrow =
            mind.is_impulsive() && !missing.is_zero() && missing <= game.credit(me).limit;
        if can_borrow && chance(rng, 2) {
            return GameCommand::Borrow {
                amount: missing,
                installments: longest(game),
            };
        }
        return GameCommand::DeclinePurchase;
    }
    GameCommand::BuyProperty
}

fn manage(game: &Game, me: PlayerId, mind: Mind, rng: &mut GameRng) -> Option<GameCommand> {
    let mine = game.owned_by(me);
    let jailed = game.check_free(me).is_err();
    if jailed && chance(rng, 3) {
        let cards = game.cards_of(me);
        let way_out = cards.iter().find(|card| card.code == "habeas_corpus");
        return Some(way_out.map_or(GameCommand::PayBail { player: me }, |card| {
            GameCommand::PlayCard {
                card: card.id,
                target_property: None,
                target_player: None,
            }
        }));
    }
    if chance(rng, 3)
        && let Some(card) = random(
            rng,
            &game.cards_of(me).iter().map(|it| it.id).collect::<Vec<_>>(),
        )
    {
        // Often a wrong target, which has to be refused without any harm.
        let anything: Vec<PropertyId> = game.property_ids().collect();
        let owned = random(rng, &mine).filter(|_| chance(rng, 2));
        let rivals: Vec<PlayerId> = game
            .public_players()
            .iter()
            .map(|player| player.id)
            .filter(|&id| id != me && game.is_active(id))
            .collect();
        let target_player = random(rng, &rivals).filter(|_| !chance(rng, 3));
        return Some(GameCommand::PlayCard {
            card,
            target_property: owned.or_else(|| random(rng, &anything)),
            target_player,
        });
    }
    if chance(rng, 30)
        && let Some(loan) = game
            .loans_of(me)
            .into_iter()
            .find(|loan| loan.borrower == me)
    {
        let most = u8::try_from(loan.remaining).unwrap_or(u8::MAX);
        return Some(GameCommand::PayAhead {
            loan: loan.id,
            installments: if chance(rng, 2) { 1 } else { most },
        });
    }
    if mind.is_impulsive() && chance(rng, 40) {
        let amount = between(rng, game.credit(me).limit, 10, 105);
        return Some(GameCommand::Borrow {
            amount,
            installments: longest(game),
        });
    }
    let property = *mine
        .iter()
        .find(|&&property| !game.build_options(me, property).is_empty())?;
    let kind = game
        .build_options(me, property)
        .first()
        .filter(|option| option.cost.cents() * 2 <= mind.spendable(game, me).cents())
        .map(|option| match option.level {
            1 => WorksKind::ALL[pick(rng, WorksKind::ALL.len())],
            _ => option.kind,
        })?;
    Some(GameCommand::Build { property, kind })
}

/// Works first, then the bank, then the creditor and the friends.
fn raise_money(
    game: &Game,
    me: PlayerId,
    debt: Debt,
    stuck: u32,
    rng: &mut GameRng,
) -> Option<GameCommand> {
    if stuck > PATIENCE {
        return Some(GameCommand::DeclareBankruptcy);
    }
    let mine = game.owned_by(me);
    let missing = debt.amount.checked_sub(game.balance(me)).ok()?;
    if missing <= game.credit(me).limit && stuck < 3 {
        return Some(GameCommand::Borrow {
            amount: missing,
            installments: longest(game),
        });
    }
    if let Some(property) = random(rng, &mine) {
        if game.has_building(property) {
            return Some(GameCommand::SellBuilding { property });
        }
        if chance(rng, 12) {
            return Some(GameCommand::SellProperty { property });
        }
        if chance(rng, 8) {
            let mut terms = Terms::default();
            terms.receives.properties.insert(property);
            terms.gives.cash = between(rng, game.quote(property), 50, 90);
            return Some(GameCommand::PublishSale { terms });
        }
    }
    let can_ask = debt.creditor.is_some() && debt.proposed_installments.is_none();
    (can_ask && chance(rng, 10)).then_some(GameCommand::ProposeInstallments {
        installments: longest(game),
    })
}
