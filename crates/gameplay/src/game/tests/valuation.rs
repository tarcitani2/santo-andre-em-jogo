use super::*;

#[test]
fn a_company_charges_by_the_dice_and_by_how_many_the_owner_has() {
    let mut game = table();
    let (rail, mall) = (game.company(Sector::Rail), game.company(Sector::Mall));
    let per_pip = game.rent(rail);
    game.give(BIA, &[rail]);
    let before = game.balance(BIA);
    game.visit(rail);
    let fare = per_pip.times(7).unwrap();
    assert_eq!(game.balance(BIA), before.checked_add(fare).unwrap());

    game.give(BIA, &[mall]);
    assert_eq!(game.rent(rail), per_pip.times(2).unwrap());
    game.visit(rail);
    let total = before.checked_add(fare.times(3).unwrap()).unwrap();
    assert_eq!(game.balance(BIA), total);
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
    game.players[0].bankrupt = true;
    game.turn = CAIO;
    game.phase = Phase::AwaitingEndTurn;
    game.run(CAIO, GameCommand::EndTurn).unwrap();
    assert_eq!((game.turn, game.round), (BIA, 3));
}
