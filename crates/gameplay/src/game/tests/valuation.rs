use sa_domain::Dice;

use super::*;
use crate::RuleError;

#[test]
fn a_company_costs_more_when_the_owner_has_others() {
    let mut game = table();
    let (rail, mall) = (game.company(Sector::Rail), game.company(Sector::Mall));
    let per_pip = game.rent(rail);
    game.give(BIA, &[rail]);
    assert_eq!(game.rent(rail), per_pip);
    game.give(BIA, &[mall]);
    assert_eq!(game.rent(rail), per_pip.times(2).unwrap());
}

#[test]
fn a_round_ends_when_the_turn_comes_back_and_raises_every_quote() {
    let mut game = table();
    let street = street(0, 0);
    let (reference, rent) = (game.quote(street), game.rent(street));
    let step = game.content.rules.inflation_per_round;
    let events = game.full_round();
    let rounds = events
        .iter()
        .filter(|event| matches!(event, GameEvent::RoundStarted { .. }));
    assert_eq!(
        rounds.collect::<Vec<_>>(),
        [&GameEvent::RoundStarted { round: 2 }]
    );
    assert_eq!(game.view_for(ANA, T0).round, 2);
    let raised = reference
        .checked_add(reference.scale(step).unwrap())
        .unwrap();
    assert_eq!(game.quote(street), raised);
    assert!(game.rent(street) > rent);

    // The first seat is gone, so the round now ends with the second one.
    game.set_cash(ANA, 0);
    game.players[0].is_out = true;
    game.turn = CAIO;
    game.phase = Phase::AwaitingEndTurn;
    game.run(CAIO, GameCommand::EndTurn).unwrap();
    assert_eq!((game.turn, game.round), (BIA, 3));
}

fn fare_of(events: &[GameEvent]) -> (Dice, Money) {
    let fare = events.iter().find_map(|event| match event {
        GameEvent::FareRolled { dice, amount, .. } => Some((*dice, *amount)),
        _ => None,
    });
    fare.expect("the dice of the visit")
}

#[test]
fn a_company_charges_by_dice_rolled_there() {
    let mut game = table();
    let rail = game.company(Sector::Rail);
    game.give(BIA, &[rail]);
    game.set_cash(ANA, 9_000_000);
    let arrival = game.visit(rail);
    assert!(arrival.is_empty(), "nothing is paid before the dice");
    assert_eq!(game.phase, Phase::AwaitingFare { property: rail });
    for early in [GameCommand::EndTurn, GameCommand::BuyProperty] {
        assert_eq!(game.run(ANA, early), Err(RuleError::WrongPhase.into()));
    }
    let stranger = game.run(BIA, GameCommand::RollDice);
    assert_eq!(stranger, Err(RuleError::NotYourTurn.into()));

    let (ana, bia) = (game.balance(ANA), game.balance(BIA));
    let position = game.player(ANA).unwrap().position;
    let events = game.run(ANA, GameCommand::RollDice).unwrap();
    let (dice, amount) = fare_of(&events);
    let pips = u32::from(dice[0] + dice[1]);
    assert_eq!(amount, game.rent(rail).times(pips).unwrap());
    assert_eq!(game.balance(ANA), ana.checked_sub(amount).unwrap());
    assert_eq!(game.balance(BIA), bia.checked_add(amount).unwrap());
    assert_eq!(game.player(ANA).unwrap().position, position, "nobody walks");
    assert_eq!(game.phase, Phase::AwaitingEndTurn);
}

#[test]
fn a_visit_that_costs_nothing_needs_no_dice() {
    let mut game = table();
    let rail = game.company(Sector::Rail);
    game.give(ANA, &[rail]);
    game.visit(rail);
    assert_eq!(game.phase, Phase::AwaitingEndTurn, "at home");

    game.give(BIA, &[rail]);
    game.title_mut(rail).unwrap().passes.insert(ANA, 1);
    let events = game.visit(rail);
    assert!(matches!(events[..], [GameEvent::RentWaived { .. }]));
    assert_eq!(game.phase, Phase::AwaitingEndTurn);
}

#[test]
fn whoever_buys_the_company_before_the_dice_pays_nothing() {
    let mut game = table();
    let rail = game.company(Sector::Rail);
    game.give(BIA, &[rail]);
    game.visit(rail);
    game.set_owner(rail, Some(ANA));
    game.review_turn(&mut Vec::new()).unwrap();
    assert_eq!(game.phase, Phase::AwaitingEndTurn);
}

#[test]
fn a_skipped_turn_still_pays_the_company() {
    let mut game = table();
    let rail = game.company(Sector::Rail);
    game.give(BIA, &[rail]);
    game.set_cash(ANA, 9_000_000);
    game.visit(rail);
    let before = game.balance(BIA);
    let (_, amount) = fare_of(&game.skip_turn(T0).unwrap());
    assert_eq!(game.balance(BIA), before.checked_add(amount).unwrap());

    // Without cash or properties, it bankrupts immediately instead of skipping.
    let mut broke = table();
    broke.give(BIA, &[rail]);
    broke.set_cash(ANA, 0);
    broke.visit(rail);
    let events = broke.skip_turn(T0).unwrap();
    assert!(events.contains(&GameEvent::PlayerBankrupt { player: ANA }));

    // With enough property value, it forces the player to sell or go bankrupt.
    let mut asset_rich = table();
    let mine = street(7, 0);
    asset_rich.give(BIA, &[rail]);
    asset_rich.give(ANA, &[mine]);
    asset_rich.set_cash(ANA, 0);
    asset_rich.visit(rail);
    let events = asset_rich.skip_turn(T0).unwrap();
    assert!(
        events
            .iter()
            .any(|ev| matches!(ev, GameEvent::DebtForced { player: ANA, .. }))
    );
    assert_eq!(asset_rich.turn, ANA);
}
