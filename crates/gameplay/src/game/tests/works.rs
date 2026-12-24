use sa_contracts::Terms;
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
    game.advance(LogicalTime(10_000));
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

    // Caio refuses first and changes his mind.
    game.run(CAIO, answer(requests[1], false)).unwrap();
    game.run(ANA, ask(mine, caios, Money::ZERO)).unwrap();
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
fn t04_a_permit_survives_the_sale_of_both_streets() {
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
    sell_to(&mut game, BIA, CAIO, bias);
    assert!(game.check_build(ANA, mine).is_ok());
    // The permit belongs to the land, so the next owner can build too.
    sell_to(&mut game, ANA, BIA, mine);
    assert!(game.check_build(BIA, mine).is_ok());
}

#[test]
fn land_of_the_bank_forbids_nothing_and_one_signature_covers_all_streets_of_an_owner() {
    let mut game = table();
    let [mine, bias, also_bias] = [street(0, 0), street(0, 1), street(0, 2)];
    game.give(ANA, &[mine]);
    assert!(game.check_build(ANA, mine).is_ok());
    game.give(BIA, &[bias, also_bias]);
    game.run(ANA, ask(mine, bias, Money::ZERO)).unwrap();
    game.run(ANA, ask(mine, also_bias, Money::ZERO)).unwrap();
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
    assert!(matches!(
        events[..],
        [
            GameEvent::PermitAnswered { .. },
            GameEvent::PermitExpired { .. }
        ]
    ));
    assert!(game.check_build(ANA, mine).is_ok());
    let needless = game.run(ANA, ask(mine, also_bias, Money::ZERO));
    assert_eq!(needless, Err(RuleError::InvalidNeighbor.into()));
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
fn a_street_grows_one_level_per_turn_with_a_single_kind() {
    let mut game = table();
    let mine = street(0, 0);
    game.give(ANA, &[mine, street(0, 1), street(0, 2)]);
    for level in 1..=3 {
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
    game.advance(LogicalTime(10_000));
    let title = game.title(mine).unwrap();
    assert_eq!((title.owner, title.building.is_some()), (Some(BIA), true));
}

#[test]
fn bankruptcy_demolishes() {
    let mut game = table();
    let mine = street(0, 0);
    game.give(ANA, &[mine]);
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
        game.built_this_turn.clear();
    }
    let full = view(&game, ANA);
    assert!(!full.can_build && full.build_options.is_empty());
    let before = game.balance(ANA);
    game.run(ANA, GameCommand::SellBuilding { property: mine })
        .unwrap();
    let refund = game.balance(ANA).checked_sub(before).unwrap();
    assert_eq!(full.sell_value, Some(refund));
}
