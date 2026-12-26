use sa_contracts::{Pass, Terms};
use sa_domain::{MoneyError, RequestId};

use super::*;
use crate::{Building, RuleError, WorksKind};

const HOME: WorksKind = WorksKind::Residential;

const fn build(property: PropertyId, kind: WorksKind) -> GameCommand {
    GameCommand::Build { property, kind }
}

const fn ask(property: PropertyId, neighbor: PropertyId, fee: Money) -> GameCommand {
    GameCommand::RequestPermit {
        property,
        neighbor,
        fee,
        pass: None,
    }
}

fn sell_to(game: &mut Game, owner: PlayerId, buyer: PlayerId, property: PropertyId) {
    let mut terms = Terms::default();
    terms.receives.properties.insert(property);
    game.run(buyer, GameCommand::PublishOffer { owner, terms })
        .unwrap();
    let negotiation = game.negotiations[0].id();
    game.run(
        owner,
        GameCommand::AcceptOffer {
            negotiation,
            version: 1,
        },
    )
    .unwrap();
    game.advance(LogicalTime(20_000));
    assert_eq!(game.title(property).unwrap().owner, Some(buyer));
}

/// Ana, Bia and Caio have one street each in the first neighbourhood.
fn divided() -> (Game, [PropertyId; 3]) {
    let mut game = table();
    let streets = [street(0, 0), street(0, 1), street(0, 2)];
    for (player, property) in [ANA, BIA, CAIO].into_iter().zip(streets) {
        game.give(player, &[property]);
    }
    (game, streets)
}

#[test]
fn t03_works_need_the_permit_of_every_other_owner() {
    let (mut game, [mine, bias, caios]) = divided();
    game.visit(mine);
    assert_eq!(
        game.run(ANA, build(mine, HOME)),
        Err(RuleError::MissingPermit.into())
    );
    let view = &game.view_for(ANA, T0).properties[mine.index()];
    assert!(!view.can_build && view.build_options.is_empty());
    assert_eq!(view.missing_permits, [bias, caios]);
    let others = &game.view_for(BIA, T0).properties[mine.index()];
    assert!(
        others.missing_permits.is_empty(),
        "only the owner is told what is missing"
    );

    let fee = money(20_000);
    game.run(ANA, ask(mine, bias, fee)).unwrap();
    game.run(ANA, ask(mine, caios, Money::ZERO)).unwrap();
    let requests: Vec<RequestId> = game.permit_requests.iter().map(|it| it.id).collect();
    let answer = |request, accept| GameCommand::AnswerPermit { request, accept };
    let refused = game.run(CAIO, answer(requests[0], true));
    assert_eq!(refused, Err(RuleError::NotYourProperty.into()));
    let (ana, bia) = (game.balance(ANA), game.balance(BIA));
    game.run(BIA, answer(requests[0], true)).unwrap();
    assert_eq!(game.balance(ANA), ana.checked_sub(fee).unwrap());
    assert_eq!(game.balance(BIA), bia.checked_add(fee).unwrap());
    assert_eq!(
        game.run(ANA, build(mine, HOME)),
        Err(RuleError::MissingPermit.into())
    );

    // Caio refuses first and changes his mind when there is something in it for him.
    game.run(CAIO, answer(requests[1], false)).unwrap();
    assert_eq!(
        game.run(ANA, ask(mine, caios, Money::ZERO)),
        Err(RuleError::JustRefused.into())
    );
    game.run(ANA, ask(mine, caios, money(1))).unwrap();
    let request = game.permit_requests[0].id;
    game.run(CAIO, answer(request, true)).unwrap();
    let view = &game.view_for(ANA, T0).properties[mine.index()];
    assert_eq!(
        (view.can_build, &view.permits[..]),
        (true, &[bias, caios][..])
    );
    assert!(view.missing_permits.is_empty());

    let cost = game.level_cost(mine);
    game.set_cash(ANA, 0);
    assert_eq!(
        game.run(ANA, build(mine, HOME)),
        Err(MoneyError::Insufficient.into())
    );
    game.set_cash(ANA, 1_000_000);
    let events = game.run(ANA, build(mine, HOME)).unwrap();
    let raised = GameEvent::BuildingRaised {
        player: ANA,
        property: mine,
        kind: HOME,
        level: 1,
    };
    assert_eq!(events, [raised]);
    assert_eq!(
        game.balance(ANA),
        money(1_000_000).checked_sub(cost).unwrap()
    );
}

#[test]
fn t04_a_permit_ends_when_any_of_the_two_streets_changes_hands() {
    let (mut game, [mine, bias, _]) = divided();
    game.set_owner(street(0, 2), None);
    game.run(ANA, ask(mine, bias, Money::ZERO)).unwrap();
    let request = game.permit_requests[0].id;
    game.run(
        BIA,
        GameCommand::AnswerPermit {
            request,
            accept: true,
        },
    )
    .unwrap();
    let missing = |game: &Game, player| game.missing_permits(player, mine).collect::<Vec<_>>();
    assert!(missing(&game, ANA).is_empty());
    game.visit(mine);
    game.run(ANA, build(mine, HOME)).unwrap();

    // Whoever buys the street of the neighbour has not agreed to anything.
    let mut resold = game.clone();
    sell_to(&mut resold, BIA, CAIO, bias);
    assert_eq!(missing(&resold, ANA), [bias]);
    assert!(
        resold.title(mine).unwrap().building.is_some(),
        "what is built stays"
    );
    resold.full_round();
    resold.visit(mine);
    let refused = Err(RuleError::MissingPermit.into());
    assert_eq!(resold.run(ANA, build(mine, HOME)), refused);

    // Nor did Bia agree with whoever buys from Ana. Buying it back does not bring it back.
    sell_to(&mut game, ANA, CAIO, mine);
    assert_eq!(missing(&game, CAIO), [bias]);
    sell_to(&mut game, CAIO, ANA, mine);
    assert_eq!(missing(&game, ANA), [bias]);
}

#[test]
fn land_of_the_bank_forbids_nothing_and_one_signature_covers_all_streets_of_an_owner() {
    let mut game = table();
    let [mine, bias, also_bias] = [street(0, 0), street(0, 1), street(0, 2)];
    game.give(ANA, &[mine]);
    game.visit(mine);
    assert!(game.check_build(ANA, mine).is_ok());
    game.give(BIA, &[bias, also_bias]);
    game.run(ANA, ask(mine, bias, money(5))).unwrap();
    game.run(ANA, ask(mine, also_bias, Money::ZERO)).unwrap();
    assert_eq!(game.permit_requests.len(), 1, "one request for each person");
    let request = game.permit_requests[0].id;
    let events = game
        .run(
            BIA,
            GameCommand::AnswerPermit {
                request,
                accept: true,
            },
        )
        .unwrap();
    assert!(matches!(events[..], [GameEvent::PermitAnswered { .. }]));
    assert!(game.check_build(ANA, mine).is_ok());
    let needless = game.run(ANA, ask(mine, also_bias, Money::ZERO));
    assert_eq!(needless, Err(RuleError::InvalidNeighbor.into()));
}

#[test]
fn a_permit_may_be_paid_with_free_visits() {
    let (mut game, [mine, bias, caios]) = divided();
    let ask_for = |property, visits| GameCommand::RequestPermit {
        property: mine,
        neighbor: bias,
        fee: Money::ZERO,
        pass: Some(Pass { property, visits }),
    };
    let not_mine = Err(RuleError::NotYourProperty.into());
    assert_eq!(game.run(ANA, ask_for(caios, 2)), not_mine);
    let nothing = Err(RuleError::InvalidAmount.into());
    assert_eq!(game.run(ANA, ask_for(mine, 0)), nothing);

    let rail = game.company(Sector::Rail);
    game.give(ANA, &[rail]);
    game.run(ANA, ask_for(rail, 2)).unwrap();
    let mut without_rail = game.clone();
    let request = game.permit_requests[0].id;
    let accept = GameCommand::AnswerPermit {
        request,
        accept: true,
    };
    game.run(BIA, accept).unwrap();
    assert_eq!(game.title(rail).unwrap().passes[&BIA], 2);
    assert_eq!(game.missing_permits(ANA, mine).collect::<Vec<_>>(), [caios]);

    // What was offered is gone, and so is the request.
    sell_to(&mut without_rail, ANA, CAIO, rail);
    assert!(without_rail.permit_requests.is_empty());
}

#[test]
fn a_permit_that_the_builder_can_no_longer_pay_expires_quietly() {
    let (mut game, [mine, bias, _]) = divided();
    game.set_cash(ANA, 10);
    let expensive = game.run(ANA, ask(mine, bias, money(11)));
    assert_eq!(expensive, Err(MoneyError::Insufficient.into()));
    game.run(ANA, ask(mine, bias, money(10))).unwrap();
    game.set_cash(ANA, 9);
    let request = game.permit_requests[0].id;
    let events = game
        .run(
            BIA,
            GameCommand::AnswerPermit {
                request,
                accept: true,
            },
        )
        .unwrap();
    assert_eq!(events, [GameEvent::PermitExpired { request }]);
    assert!(game.title(mine).unwrap().permits.is_empty());
}

#[test]
fn a_street_grows_one_level_per_visit_with_a_single_kind() {
    let mut game = table();
    let mine = street(0, 0);
    game.give(ANA, &[mine, street(0, 1), street(0, 2)]);
    for level in 1..=3 {
        game.visit(mine);
        let events = game.run(ANA, build(mine, HOME)).unwrap();
        assert!(
            matches!(events[..], [GameEvent::BuildingRaised { level: raised, .. }] if raised == level)
        );
        let refused = game.run(ANA, build(mine, HOME));
        let expected = if level == 3 {
            RuleError::MaxLevel
        } else {
            RuleError::AlreadyBuilt
        };
        assert_eq!(refused, Err(expected.into()));
        game.full_round();
        if level < 3 {
            game.visit(mine);
            let refused = game.run(ANA, build(mine, WorksKind::Industrial));
            assert_eq!(refused, Err(RuleError::OtherBuildingKind.into()));
        }
    }
    assert_eq!(
        game.run(BIA, build(mine, HOME)),
        Err(RuleError::NotYourTurn.into())
    );
    let rail = game.company(Sector::Rail);
    game.give(ANA, &[rail]);
    assert_eq!(
        game.run(ANA, build(rail, HOME)),
        Err(RuleError::NotAStreet.into())
    );
}

#[test]
fn the_visit_that_buys_a_street_does_not_build_on_it() {
    let mut game = table();
    let mine = street(0, 0);
    game.visit(mine);
    game.run(ANA, GameCommand::BuyProperty).unwrap();
    let refused = Err(RuleError::NotOnTheStreet.into());
    assert_eq!(game.run(ANA, build(mine, HOME)), refused);
    // Still standing there in the next turn is not a new visit.
    game.full_round();
    assert_eq!(game.phase, Phase::AwaitingRoll);
    assert_eq!(game.run(ANA, build(mine, HOME)), refused);
    game.visit(mine);
    assert!(game.run(ANA, build(mine, HOME)).is_ok());
}

#[test]
fn there_is_one_work_per_turn_and_only_where_the_player_stopped() {
    let mut game = table();
    let [here, there] = [street(0, 0), street(1, 0)];
    game.give(ANA, &[here, there]);
    game.visit(here);
    let refused = Err(RuleError::NotOnTheStreet.into());
    assert_eq!(game.run(ANA, build(there, HOME)), refused);
    game.run(ANA, build(here, HOME)).unwrap();
    // Selling the level or being carried to another street gives no second chance.
    game.run(ANA, GameCommand::SellBuilding { property: here })
        .unwrap();
    let again = Err(RuleError::AlreadyBuilt.into());
    assert_eq!(game.run(ANA, build(here, HOME)), again);
    game.visit(there);
    assert_eq!(game.run(ANA, build(there, HOME)), again);
    game.full_round();
    game.visit(there);
    assert!(game.run(ANA, build(there, HOME)).is_ok());
}

#[test]
fn a_street_received_during_the_visit_waits_for_the_next_one() {
    let mut game = table();
    let property = street(0, 0);
    game.give(BIA, &[property]);
    game.visit(property);
    sell_to(&mut game, BIA, ANA, property);
    let refused = Err(RuleError::NotOnTheStreet.into());
    assert_eq!(game.run(ANA, build(property, HOME)), refused);

    game.full_round();
    game.visit(property);
    game.set_owner(property, Some(BIA));
    assert!(!game.view_for(BIA, T0).properties[property.index()].can_build);
}

#[test]
fn works_change_the_rent_the_quote_and_the_neighbours() {
    let mut game = table();
    let (mine, next) = (street(3, 0), street(3, 1));
    let before = (game.quote(mine), game.rent(mine), game.quote(next));
    let raise = |game: &mut Game, kind, level| {
        game.give(ANA, &[mine]);
        game.titles[mine.index()].building = Some(Building { kind, level });
        (game.quote(mine), game.rent(mine), game.quote(next))
    };
    let home = raise(&mut game, HOME, 2);
    let factory = raise(&mut game, WorksKind::Industrial, 2);
    let party = raise(&mut game, WorksKind::Entertainment, 2);
    assert!(home.0 > before.0 && home.1 > before.1 && home.2 > before.2);
    assert!(
        factory.1 > home.1 && factory.2 < before.2,
        "industry pushes the neighbours down"
    );
    assert!(party.0 > home.0 && party.1 > factory.1);
    assert_eq!(
        game.quote(street(4, 0)),
        table().quote(street(4, 0)),
        "other neighbourhoods"
    );
}

#[test]
fn selling_a_level_returns_half_and_voids_the_offers_over_it() {
    let mut game = table();
    let mine = street(0, 0);
    game.give(ANA, &[mine]);
    let sell = GameCommand::SellBuilding { property: mine };
    assert_eq!(
        game.run(ANA, sell.clone()),
        Err(RuleError::NoBuilding.into())
    );
    game.visit(mine);
    game.run(ANA, build(mine, HOME)).unwrap();
    let mut terms = Terms::default();
    terms.receives.properties.insert(mine);
    game.run(
        BIA,
        GameCommand::PublishOffer {
            owner: ANA,
            terms: terms.clone(),
        },
    )
    .unwrap();

    let cash = game.balance(ANA);
    let events = game.run(ANA, sell.clone()).unwrap();
    assert!(matches!(
        events[..],
        [
            GameEvent::BuildingSold { level: 0, .. },
            GameEvent::NegotiationClosed { .. }
        ]
    ));
    let half = game.level_cost(mine).cents() / 2;
    assert_eq!(game.balance(ANA).cents(), cash.cents() + half);
    assert_eq!(game.title(mine).unwrap().building, None);

    // After accepting to sell, the owner cannot strip the street.
    game.full_round();
    game.visit(mine);
    game.run(ANA, build(mine, HOME)).unwrap();
    game.run(BIA, GameCommand::PublishOffer { owner: ANA, terms })
        .unwrap();
    let negotiation = game.negotiations[0].id();
    game.run(
        ANA,
        GameCommand::AcceptOffer {
            negotiation,
            version: 1,
        },
    )
    .unwrap();
    assert_eq!(game.run(ANA, sell), Err(RuleError::WindowOpen.into()));
    game.advance(LogicalTime(20_000));
    let title = game.title(mine).unwrap();
    assert_eq!((title.owner, title.building.is_some()), (Some(BIA), true));
}

#[test]
fn bankruptcy_demolishes() {
    let mut game = table();
    let mine = street(0, 0);
    game.give(ANA, &[mine]);
    game.visit(mine);
    game.run(ANA, build(mine, HOME)).unwrap();
    game.set_cash(ANA, 0);
    let tax = game.content.board.spaces.len() - 1;
    game.land(tax);
    game.run(ANA, GameCommand::DeclareBankruptcy).unwrap();
    let title = game.title(mine).unwrap();
    assert_eq!((title.owner, title.building), (None, None));
}

#[test]
fn the_view_brings_the_exact_numbers_of_each_option() {
    let mut game = table();
    let mine = street(0, 0);
    game.give(ANA, &[mine]);
    let view = |game: &Game, player| game.view_for(player, T0).properties[mine.index()].clone();
    assert!(!view(&game, ANA).can_build, "nobody is there");
    game.visit(mine);
    assert_eq!(view(&game, ANA).build_options.len(), 4);
    assert_eq!(view(&game, ANA).sell_value, None);
    assert!(view(&game, BIA).build_options.is_empty());
    for level in 1..=3 {
        let options = view(&game, ANA).build_options;
        let option = *options.iter().find(|it| it.kind == HOME).unwrap();
        assert_eq!(
            (options.len(), option.level),
            (if level == 1 { 4 } else { 1 }, level)
        );
        let before = game.balance(ANA);
        game.run(ANA, build(mine, HOME)).unwrap();
        assert_eq!(game.balance(ANA), before.checked_sub(option.cost).unwrap());
        assert_eq!(
            game.rent(mine),
            option.rent,
            "what was promised is what is charged"
        );
        game.has_built = false;
        game.visit(mine);
    }
    let full = view(&game, ANA);
    assert!(!full.can_build && full.build_options.is_empty());
    let before = game.balance(ANA);
    game.run(ANA, GameCommand::SellBuilding { property: mine })
        .unwrap();
    let refund = game.balance(ANA).checked_sub(before).unwrap();
    assert_eq!(full.sell_value, Some(refund));
}
