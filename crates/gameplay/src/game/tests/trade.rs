use sa_contracts::{Bundle, ContractError, Pass, Share, Terms};
use sa_domain::{ListingId, LoanId, NegotiationId};
use sa_economy::Loan;

use super::*;
use crate::{Building, Debt, RuleError, WorksKind};

const DEADLINE: LogicalTime = LogicalTime(20_000);

impl Game {
    /// `owner` sells and `buyer` accepts, without rivals.
    fn trade(&mut self, owner: PlayerId, buyer: PlayerId, terms: Terms) -> Vec<GameEvent> {
        self.run(owner, GameCommand::PublishSale { terms }).unwrap();
        let listing = self.listings.last().unwrap();
        let accept = GameCommand::AcceptSale {
            listing: self.view_for(owner, T0).sales.last().unwrap().id,
        };
        assert_eq!(
            listing.terms,
            self.view_for(buyer, T0).sales.last().unwrap().terms
        );
        self.run(buyer, accept).unwrap();
        let events = self.advance(DEADLINE);
        self.check_invariants().unwrap();
        events
    }

    fn lend_to(&mut self, borrower: PlayerId, lender: PlayerId) -> LoanId {
        let id = LoanId(self.new_id());
        self.loans.push(Loan {
            id,
            lender: Some(lender),
            borrower,
            installment: money(50_000),
            balance: money(200_000),
            collateral: None,
            builds_name: false,
        });
        id
    }
}

fn selling(property: PropertyId, reais: i64) -> Terms {
    let mut terms = Terms::default();
    terms.gives.cash = money(reais);
    terms.receives.properties.insert(property);
    terms
}

fn share(property: PropertyId, bps: u16) -> Share {
    Share { property, bps }
}

#[test]
fn a_notice_of_sale_opens_the_window_for_the_first_to_accept() {
    let mut game = table();
    let mine = street(0, 0);
    game.give(ANA, &[mine]);
    let publish = |terms| GameCommand::PublishSale { terms };
    let not_mine = game.run(BIA, publish(selling(mine, 1)));
    assert_eq!(not_mine, Err(RuleError::TitleUnavailable.into()));
    let events = game.run(ANA, publish(selling(mine, 200_000))).unwrap();
    let GameEvent::SalePublished {
        listing,
        owner: ANA,
    } = events[0]
    else {
        panic!("{events:?}")
    };
    let accept = GameCommand::AcceptSale { listing };
    let own = game.run(ANA, accept.clone());
    assert_eq!(own, Err(ContractError::SelfDealing.into()));
    let events = game.run(BIA, accept.clone()).unwrap();
    let GameEvent::WindowOpened {
        negotiation,
        by: BIA,
    } = events[0]
    else {
        panic!("{events:?}")
    };
    assert_eq!(game.run(CAIO, accept), Err(RuleError::WindowOpen.into()));
    let terms = selling(mine, 250_000);
    game.run(CAIO, GameCommand::Intervene { negotiation, terms })
        .unwrap();
    game.advance(DEADLINE);
    let offer = sa_domain::OfferId(1);
    let choose = GameCommand::ChooseOffer {
        negotiation,
        offer,
        version: 1,
    };
    let before = game.balance(ANA);
    game.run(ANA, choose).unwrap();
    assert_eq!(game.title(mine).unwrap().owner, Some(CAIO));
    assert_eq!(
        game.balance(ANA),
        before.checked_add(money(250_000)).unwrap()
    );
}

#[test]
fn notices_can_be_withdrawn_and_leave_when_they_can_no_longer_happen() {
    let mut game = table();
    let mine = street(0, 0);
    game.give(ANA, &[mine]);
    let publish = GameCommand::PublishSale {
        terms: selling(mine, 1),
    };
    for _ in 0..3 {
        game.run(ANA, publish.clone()).unwrap();
    }
    assert_eq!(game.run(ANA, publish), Err(RuleError::TooManyOffers.into()));
    let ids: Vec<ListingId> = game
        .view_for(BIA, T0)
        .sales
        .iter()
        .map(|it| it.id)
        .collect();
    let withdraw = |listing| GameCommand::WithdrawSale { listing };
    assert_eq!(
        game.run(BIA, withdraw(ids[0])),
        Err(RuleError::UnknownSale.into())
    );
    game.run(ANA, withdraw(ids[0])).unwrap();
    game.run(BIA, GameCommand::AcceptSale { listing: ids[1] })
        .unwrap();
    let events = game.advance(DEADLINE);
    assert!(events.contains(&GameEvent::SaleWithdrawn { listing: ids[2] }));
    assert!(game.listings.is_empty());
}

#[test]
fn a_card_can_be_sold_only_by_who_shows_it() {
    let mut game = table();
    let card = game.deal(ANA, "ta_no_papel");
    let mut terms = Terms::default();
    terms.gives.cash = money(30_000);
    terms.receives.cards.insert(card);
    // Whether the guess is right or wrong, Bia hears the same.
    for guess in [card, CardId(0), CardId(999)] {
        let mut terms = terms.clone();
        terms.receives.cards = [guess].into();
        let refused = game.run(BIA, GameCommand::PublishOffer { owner: ANA, terms });
        assert_eq!(refused, Err(RuleError::HiddenItem.into()));
    }
    let mut demand = terms.clone();
    demand.gives.cards.insert(CardId(1));
    let refused = game.run(ANA, GameCommand::PublishSale { terms: demand });
    assert_eq!(refused, Err(RuleError::HiddenItem.into()));

    let mut full = game.clone();
    for code in ["propaganda", "passe_livre", "habeas_corpus"] {
        full.deal(BIA, code);
    }
    let publish = GameCommand::PublishSale {
        terms: terms.clone(),
    };
    full.run(ANA, publish.clone()).unwrap();
    let listing = full.view_for(BIA, T0).sales[0].id;
    let accept = GameCommand::AcceptSale { listing };
    assert_eq!(full.run(BIA, accept), Err(RuleError::HandFull.into()));

    game.trade(ANA, BIA, terms);
    assert_eq!(game.view_for(BIA, T0).my_cards[0].id, card);
    assert!(game.view_for(ANA, T0).my_cards.is_empty());

    // While it is on sale, everybody sees that card and no other.
    full.deal(ANA, "obra_parada");
    let sale = &full.view_for(CAIO, T0).sales[0];
    assert_eq!(sale.shown.cards.len(), 1);
    assert_eq!(sale.shown.cards[0].code, "ta_no_papel");
}

#[test]
fn an_offered_card_that_was_played_leaves_the_table() {
    let mut game = table();
    let theirs = street(0, 0);
    game.give(BIA, &[theirs]);
    let card = game.deal(ANA, "passe_livre");
    let mut terms = Terms::default();
    terms.gives.cards.insert(card);
    terms.receives.properties.insert(theirs);
    game.run(ANA, GameCommand::PublishOffer { owner: BIA, terms })
        .unwrap();
    let play = GameCommand::PlayCard {
        card,
        target_property: None,
        target_player: None,
    };
    // While the offer is fresh the card is promised. A lap later it may be played after all.
    assert_eq!(
        game.run(ANA, play.clone()),
        Err(RuleError::MustHonor.into())
    );
    game.full_round();
    game.phase = Phase::AwaitingRoll;
    let events = game.run(ANA, play).unwrap();
    assert!(matches!(
        events.last(),
        Some(GameEvent::NegotiationClosed { .. })
    ));
    assert!(game.negotiations.is_empty());
}

#[test]
fn a_counteroffer_may_add_a_secret_and_the_other_side_may_keep_it() {
    let mut game = table();
    let theirs = street(0, 0);
    game.give(BIA, &[theirs]);
    let card = game.deal(BIA, "propaganda");
    let mut terms = selling(theirs, 100_000);
    game.run(
        ANA,
        GameCommand::PublishOffer {
            owner: BIA,
            terms: terms.clone(),
        },
    )
    .unwrap();
    let negotiation = game.negotiations[0].id();
    terms.receives.cards.insert(card);
    let counter = |terms, version| GameCommand::CounterOffer {
        negotiation,
        version,
        terms,
    };
    game.run(BIA, counter(terms.clone(), 1)).unwrap();
    terms.gives.cash = money(90_000);
    game.run(ANA, counter(terms.clone(), 2)).unwrap();
    // A rival also saw it, but cannot ask for anything else.
    game.run(
        BIA,
        GameCommand::AcceptOffer {
            negotiation,
            version: 3,
        },
    )
    .unwrap();
    let mut less = terms.clone();
    less.receives.cards.clear();
    let rival = |terms| GameCommand::Intervene { negotiation, terms };
    assert_eq!(
        game.run(CAIO, rival(less)),
        Err(ContractError::DifferentSubject.into())
    );
    let mut more = terms.clone();
    more.receives.cards.insert(CardId(999));
    assert_eq!(
        game.run(CAIO, rival(more)),
        Err(RuleError::HiddenItem.into())
    );
    terms.gives.cash = money(95_000);
    game.run(CAIO, rival(terms)).unwrap();
}

#[test]
fn a_credit_changes_hands_with_the_same_conditions() {
    let mut game = table();
    let loan = game.lend_to(ANA, BIA);
    let mut terms = Terms::default();
    terms.gives.cash = money(150_000);
    terms.receives.loans.insert(loan);
    // A stranger may not even ask, but the borrower knows the own debt.
    let ask = GameCommand::PublishOffer {
        owner: BIA,
        terms: terms.clone(),
    };
    assert_eq!(
        game.run(CAIO, ask.clone()),
        Err(RuleError::HiddenItem.into())
    );
    let mut buyback = game.clone();
    buyback.run(ANA, ask).unwrap();
    let negotiation = buyback.negotiations[0].id();
    buyback
        .run(
            BIA,
            GameCommand::AcceptOffer {
                negotiation,
                version: 1,
            },
        )
        .unwrap();
    buyback.advance(DEADLINE);
    assert!(
        buyback.loans.is_empty(),
        "whoever buys the own debt owes nothing"
    );

    let before = game.loans[0];
    game.trade(BIA, CAIO, terms);
    assert_eq!(
        game.loans,
        [Loan {
            lender: Some(CAIO),
            ..before
        }]
    );
    let caio = game.balance(CAIO);
    game.full_round();
    assert_eq!(game.balance(CAIO), caio.checked_add(money(50_000)).unwrap());
}

#[test]
fn selling_the_credit_of_a_pending_installment_updates_the_debt() {
    let mut game = table();
    let loan = game.lend_to(ANA, BIA);
    game.set_cash(ANA, 0);
    game.full_round();
    let mut terms = Terms::default();
    terms.receives.loans.insert(loan);
    let propose = GameCommand::ProposeInstallments { installments: 2 };
    game.run(ANA, propose).unwrap();
    let mut forgiven = game.clone();

    game.trade(BIA, CAIO, terms.clone());
    let debt = Debt {
        loan: Some(loan),
        ..Debt::to(Some(CAIO), money(50_000))
    };
    assert_eq!(
        game.phase,
        Phase::AwaitingPayment { debt },
        "Caio was not asked yet"
    );

    // Given to the debtor, the debt is over and the turn goes on.
    forgiven.trade(BIA, ANA, terms);
    assert_eq!(forgiven.phase, Phase::AwaitingRoll);
}

#[test]
fn a_pass_pays_for_the_next_visits_before_any_card() {
    let mut game = table();
    let theirs = street(7, 0);
    game.give(BIA, &[theirs]);
    let mut terms = Terms::default();
    terms.gives.cash = money(10_000);
    terms.receives.passes.insert(Pass {
        property: theirs,
        visits: 2,
    });
    game.trade(BIA, ANA, terms);
    game.players[0].free_rents = 1;
    let before = game.balance(ANA);
    for left in [1, 0] {
        let events = game.visit(theirs);
        assert_eq!(
            events,
            [GameEvent::RentWaived {
                player: ANA,
                property: theirs
            }]
        );
        let passes = &game.view_for(CAIO, T0).properties[theirs.index()].passes;
        assert_eq!(passes.first().map_or(0, |pass| pass.visits), left);
        assert_eq!(game.players[0].free_rents, 1);
    }
    game.visit(theirs);
    assert_eq!((game.balance(ANA), game.players[0].free_rents), (before, 0));
    game.visit(theirs);
    assert!(game.balance(ANA) < before);
}

#[test]
fn a_partner_receives_part_of_each_rent() {
    let mut game = table();
    let theirs = street(7, 0);
    game.give(BIA, &[theirs]);
    let mut terms = Terms::default();
    terms.gives.cash = money(100_000);
    terms.receives.shares.insert(share(theirs, 2_500));
    game.trade(BIA, CAIO, terms.clone());
    let (bia, caio) = (game.balance(BIA), game.balance(CAIO));
    let rent = game.rent(theirs);
    let part = rent.scale(sa_domain::BasisPoints(2_500)).unwrap();
    let events = game.visit(theirs);
    let paid = GameEvent::SharePaid {
        owner: BIA,
        partner: CAIO,
        property: theirs,
        amount: part,
    };
    assert!(events.contains(&paid));
    assert_eq!(game.balance(CAIO), caio.checked_add(part).unwrap());
    let rest = rent.checked_sub(part).unwrap();
    assert_eq!(game.balance(BIA), bia.checked_add(rest).unwrap());

    // At most 90% of the rent can be promised, adding up everybody.
    terms.receives.shares = [share(theirs, 6_501)].into();
    let greedy = GameCommand::PublishSale {
        terms: terms.clone(),
    };
    assert_eq!(game.run(BIA, greedy), Err(RuleError::TooManyShares.into()));
    terms.receives.shares = [share(theirs, 6_500)].into();
    game.trade(BIA, ANA, terms);
    assert_eq!(
        game.titles[theirs.index()].shares,
        [(ANA, 6_500), (CAIO, 2_500)].into()
    );
}

#[test]
fn a_seller_can_keep_part_of_the_rent() {
    let mut game = table();
    let mine = street(7, 0);
    game.give(ANA, &[mine]);
    let mut terms = selling(mine, 500_000);
    terms.gives.shares.insert(share(mine, 2_000));
    game.trade(ANA, BIA, terms);
    let title = game.title(mine).unwrap();
    assert_eq!(
        (title.owner, &title.shares),
        (Some(BIA), &[(ANA, 2_000)].into())
    );

    // Ana buys it back: nobody is a partner of oneself.
    game.trade(BIA, ANA, selling(mine, 1));
    assert!(game.title(mine).unwrap().shares.is_empty());

    // Nobody grants what is leaving or belongs to someone else.
    let mut absurd = selling(mine, 1);
    absurd.receives.shares.insert(share(mine, 100));
    let refused = game.run(ANA, GameCommand::PublishSale { terms: absurd });
    assert_eq!(refused, Err(RuleError::TitleUnavailable.into()));
}

#[test]
fn everything_on_a_street_follows_it_to_the_new_owner_but_not_to_the_bank() {
    let mut game = table();
    let mine = street(0, 0);
    game.give(ANA, &[mine]);
    let building = Building {
        kind: WorksKind::Commercial,
        level: 2,
    };
    let title = &mut game.titles[mine.index()];
    title.building = Some(building);
    title.shares.insert(CAIO, 1_000);
    title.passes.insert(CAIO, 3);
    game.trade(ANA, BIA, selling(mine, 1));
    let title = game.title(mine).unwrap();
    assert_eq!(title.building, Some(building));
    assert_eq!((title.shares.len(), title.passes.len()), (1, 1));
    game.set_owner(mine, None);
    let title = game.title(mine).unwrap();
    assert!(title.building.is_none() && title.shares.is_empty() && title.passes.is_empty());
}

#[test]
fn a_new_partner_voids_the_offers_made_without_knowing() {
    let mut game = table();
    let mine = street(0, 0);
    game.give(ANA, &[mine]);
    let terms = selling(mine, 100_000);
    game.run(BIA, GameCommand::PublishOffer { owner: ANA, terms })
        .unwrap();
    let mut grant = Terms::default();
    grant.receives.shares.insert(share(mine, 5_000));
    let events = game.trade(ANA, CAIO, grant);
    let closed = |event: &GameEvent| matches!(event, GameEvent::NegotiationClosed { .. });
    assert!(events.iter().any(closed));
    assert!(game.negotiations.is_empty());
}

#[test]
fn partners_also_wait_when_the_rent_is_split_in_installments() {
    let mut game = table();
    let theirs = street(7, 0);
    game.give(BIA, &[theirs]);
    let shares = &mut game.titles[theirs.index()].shares;
    shares.extend([(ANA, 1_000), (CAIO, 2_000)]);
    game.set_cash(ANA, 0);
    let rent = game.rent(theirs);
    game.visit(theirs);
    game.run(ANA, GameCommand::ProposeInstallments { installments: 2 })
        .unwrap();
    game.run(BIA, GameCommand::AnswerInstallments { accept: true })
        .unwrap();
    let owed = |lender| game.owed_to(lender);
    let percent = |bps| rent.scale(sa_domain::BasisPoints(bps)).unwrap();
    // Ana is a partner too, so her own 10% is simply not owed.
    assert_eq!((owed(BIA), owed(CAIO)), (percent(7_000), percent(2_000)));
    assert_eq!(game.owed_by(ANA), percent(9_000));
}

#[test]
fn tiny_rents_never_pay_partners_more_than_there_is() {
    let mut game = table();
    let theirs = street(0, 0);
    game.give(BIA, &[theirs]);
    let shares = &mut game.titles[theirs.index()].shares;
    shares.extend([(ANA, 4_500), (CAIO, 4_500)]);
    for cents in 0..20 {
        let amount = Money::from_cents(cents).unwrap();
        let debt = Debt {
            property: Some(theirs),
            ..Debt::to(Some(BIA), amount)
        };
        let parts = game.split_rent(BIA, debt);
        let total: i64 = parts.iter().map(|(_, part)| part.cents()).sum();
        assert_eq!(total, cents, "{parts:?}");
    }
}

#[test]
fn whoever_leaves_is_no_longer_a_partner() {
    let mut game = table();
    let theirs = street(0, 0);
    game.give(BIA, &[theirs]);
    let title = &mut game.titles[theirs.index()];
    title.shares.insert(ANA, 1_000);
    title.passes.insert(ANA, 1);
    game.set_cash(ANA, 0);
    game.land(39);
    game.run(ANA, GameCommand::DeclareBankruptcy).unwrap();
    let title = game.title(theirs).unwrap();
    assert!(title.shares.is_empty() && title.passes.is_empty());
}

#[test]
fn prisoners_do_not_sell_but_old_messages_still_parse() {
    let mut game = table();
    let mine = street(0, 0);
    game.give(ANA, &[mine]);
    game.draw("flagrante");
    let publish = GameCommand::PublishSale {
        terms: selling(mine, 1),
    };
    assert_eq!(game.run(ANA, publish), Err(RuleError::Jailed.into()));

    // Clients may leave out what they do not use.
    let bundle: Bundle = serde_json::from_str(r#"{"cash":5,"properties":[1]}"#).unwrap();
    assert!(bundle.cards.is_empty() && bundle.shares.is_empty());
    let id = NegotiationId(1);
    let command = serde_json::to_value(GameCommand::KeepProperty { negotiation: id }).unwrap();
    assert_eq!(command["action"], "keep_property");
}

#[test]
fn a_partner_who_goes_bankrupt_on_the_shared_street_keeps_nothing() {
    let mut game = table();
    let theirs = street(7, 0);
    game.give(BIA, &[theirs]);
    let shares = &mut game.titles[theirs.index()].shares;
    shares.extend([(ANA, 4_000), (CAIO, 1_000)]);
    game.set_cash(ANA, 100);
    let (bia, caio) = (game.balance(BIA), game.balance(CAIO));
    game.visit(theirs);
    game.run(ANA, GameCommand::DeclareBankruptcy).unwrap();
    assert_eq!(game.balance(ANA), Money::ZERO);
    // Ana's own part of the rent was never a debt. The other two keep 1 to 5 between them.
    let gained = |id, before| game.balance(id).checked_sub(before).unwrap().cents();
    assert_eq!(gained(CAIO, caio), 1_666);
    assert_eq!(gained(BIA, bia), 8_333);
}

#[test]
fn the_bank_buys_any_property_for_half_and_frees_it() {
    let mut game = table();
    let [mine, theirs] = [street(3, 0), street(3, 1)];
    game.give(ANA, &[mine]);
    game.give(BIA, &[theirs]);
    game.titles[mine.index()].building = Some(crate::Building {
        kind: crate::WorksKind::Residential,
        level: 2,
    });
    let sell = |property| GameCommand::SellProperty { property };
    let shown =
        |game: &Game, who: PlayerId| game.view_for(who, T0).properties[mine.index()].bank_price;
    // Half of the quote, and half of what each of the two levels cost.
    let price =
        Money::from_cents(game.quote(mine).cents() / 2 + game.level_cost(mine).cents()).unwrap();
    assert_eq!(shown(&game, ANA), Some(price));
    assert_eq!(shown(&game, BIA), None, "only the owner is offered a price");

    let not_mine = Err(RuleError::NotYourProperty.into());
    assert_eq!(game.run(ANA, sell(theirs)), not_mine);
    let not_now = Err(RuleError::NotYourTurn.into());
    assert_eq!(game.run(BIA, sell(theirs)), not_now);

    // Whoever wanted to buy it hears that it is gone.
    let mut terms = Terms::default();
    terms.receives.properties.insert(mine);
    game.run(BIA, GameCommand::PublishOffer { owner: ANA, terms })
        .unwrap();
    let before = game.balance(ANA);
    let events = game.run(ANA, sell(mine)).unwrap();
    assert!(matches!(
        events[..],
        [
            GameEvent::PropertySoldToBank { .. },
            GameEvent::NegotiationClosed { .. }
        ]
    ));
    assert_eq!(game.balance(ANA), before.checked_add(price).unwrap());
    let title = game.title(mine).unwrap();
    assert_eq!((title.owner, title.building), (None, None));
    // Buying it back costs the whole quote, so nobody earns by going around.
    assert!(game.quote(mine) > game.bank_price(mine).unwrap());
}

#[test]
fn selling_to_the_bank_pays_a_debt_and_the_partners() {
    let mut game = table();
    let mine = street(7, 0);
    game.give(ANA, &[mine]);
    game.titles[mine.index()].shares.insert(CAIO, 2_000);
    game.set_cash(ANA, 0);
    game.land(39);
    let Phase::AwaitingPayment { debt } = game.phase else {
        panic!("Ana should owe the tax");
    };
    let (price, caio) = (game.bank_price(mine).unwrap(), game.balance(CAIO));
    let events = game
        .run(ANA, GameCommand::SellProperty { property: mine })
        .unwrap();
    let part = price.scale(sa_domain::BasisPoints(2_000)).unwrap();
    assert!(
        matches!(events[1], GameEvent::SharePaid { partner: CAIO, amount, .. } if amount == part)
    );
    assert_eq!(game.balance(CAIO), caio.checked_add(part).unwrap());
    assert!(game.balance(ANA) >= debt.amount);
    game.run(ANA, GameCommand::PayDebt).unwrap();
    assert_eq!(game.phase, Phase::AwaitingEndTurn);
}

#[test]
fn a_property_that_is_not_free_does_not_go_to_the_bank() {
    // The buyer who is waiting for the clock keeps the right to it.
    let mut game = table();
    let mine = street(0, 0);
    game.give(ANA, &[mine]);
    let mut terms = Terms::default();
    terms.receives.properties.insert(mine);
    game.run(BIA, GameCommand::PublishOffer { owner: ANA, terms })
        .unwrap();
    let accept = GameCommand::AcceptOffer {
        negotiation: game.negotiations[0].id(),
        version: 1,
    };
    game.run(ANA, accept).unwrap();
    let sell = GameCommand::SellProperty { property: mine };
    assert_eq!(
        game.run(ANA, sell.clone()),
        Err(RuleError::WindowOpen.into())
    );

    // Nor does whoever is in prison sell.
    let mut game = table();
    game.give(ANA, &[mine]);
    game.send_to_jail(ANA, &mut Vec::new()).unwrap();
    assert_eq!(game.run(ANA, sell), Err(RuleError::Jailed.into()));
}
