use sa_contracts::Terms;
use sa_domain::{GameRng, MoneyError};

use super::*;
use crate::{Debt, ReleaseReason, RuleError, WorksKind};

const TURNS: u8 = 3;

/// Ana was sent to prison and it is her turn again.
fn prisoner() -> Game {
    let mut game = table();
    let order = game.content.board.jail() + 20;
    let events = game.land(order);
    assert_eq!(
        events,
        [GameEvent::SentToJail { player: ANA }],
        "no salary on the way"
    );
    assert_eq!(game.view_for(BIA, T0).players[0].jailed, Some(TURNS));
    assert_eq!(game.players[0].position, game.content.board.jail());
    game.full_round();
    game
}

/// Makes the next roll a double, or anything else.
fn rig_dice(game: &mut Game, double: bool) {
    let wanted = |seed: &u64| {
        let [a, b] = GameRng::from_seed(*seed).roll();
        (a == b) == double
    };
    game.rng = GameRng::from_seed((0..).find(wanted).unwrap());
}

#[test]
fn t07_anyone_can_pay_the_bail_once() {
    let mut game = prisoner();
    let bail = game.view_for(ANA, T0).bail;
    let (ana, bia) = (game.balance(ANA), game.balance(BIA));
    let pay = GameCommand::PayBail { player: ANA };
    let events = game.run(BIA, pay.clone()).unwrap();
    let released = GameEvent::ReleasedFromJail {
        player: ANA,
        paid_by: Some(BIA),
        reason: ReleaseReason::Bail,
    };
    assert_eq!(events, [released]);
    assert_eq!(game.balance(ANA), ana);
    assert_eq!(game.balance(BIA), bia.checked_sub(bail).unwrap());
    assert_eq!(game.run(BIA, pay.clone()), Err(RuleError::NotJailed.into()));

    // Ana pays her own and rolls at once.
    let mut game = prisoner();
    game.run(ANA, pay.clone()).unwrap();
    game.run(ANA, GameCommand::RollDice).unwrap();
    assert_ne!(game.players[0].position, game.content.board.jail());

    let mut game = prisoner();
    game.set_cash(CAIO, 0);
    assert_eq!(game.run(CAIO, pay), Err(MoneyError::Insufficient.into()));
}

#[test]
fn a_double_opens_the_door_and_walks() {
    let mut game = prisoner();
    rig_dice(&mut game, true);
    let events = game.run(ANA, GameCommand::RollDice).unwrap();
    let GameEvent::DiceRolled { dice, from, to, .. } = events[0] else {
        panic!("{events:?}")
    };
    assert_eq!(to - from, usize::from(dice[0] * 2));
    assert!(matches!(
        events[1],
        GameEvent::ReleasedFromJail {
            reason: ReleaseReason::Dice,
            paid_by: None,
            ..
        }
    ));
    assert_eq!(game.players[0].jailed, None);
}

#[test]
fn the_third_failed_attempt_charges_the_bail_and_frees() {
    let mut game = prisoner();
    for left in (0..TURNS).rev() {
        rig_dice(&mut game, false);
        if left == 0 {
            game.set_cash(ANA, 1);
        }
        let events = game.run(ANA, GameCommand::RollDice).unwrap();
        assert!(matches!(events[0], GameEvent::DiceRolled { from, to, .. } if from == to));
        assert_eq!(game.players[0].jailed, (left > 0).then_some(left));
        if left > 0 {
            assert_eq!(game.phase, Phase::AwaitingEndTurn);
            game.full_round();
        }
    }
    // Without the money the bail is a debt like any other, and Ana is already free to sell.
    let bail = game.content.rules.jail.bail;
    let debt = Debt {
        amount: bail,
        ..Debt::default()
    };
    assert_eq!(game.phase, Phase::AwaitingPayment { debt });
    game.set_cash(ANA, 1_000_000);
    game.run(ANA, GameCommand::PayDebt).unwrap();
    assert_eq!(game.phase, Phase::AwaitingEndTurn);
}

#[test]
fn a_prisoner_receives_rent_but_does_not_trade_or_build() {
    let mut game = prisoner();
    let (mine, bias) = (street(0, 0), street(1, 0));
    game.give(ANA, &[mine]);
    game.give(BIA, &[bias]);
    let refused = Err(RuleError::Jailed.into());
    let build = GameCommand::Build {
        property: mine,
        kind: WorksKind::Commercial,
    };
    assert_eq!(game.run(ANA, build), refused);
    assert!(!game.view_for(ANA, T0).properties[mine.index()].can_build);
    let offer = |owner, property| {
        let mut terms = Terms::default();
        terms.receives.properties.insert(property);
        GameCommand::PublishOffer { owner, terms }
    };
    assert_eq!(game.run(BIA, offer(ANA, mine)), refused);
    assert_eq!(game.run(ANA, offer(BIA, bias)), refused);

    let cash = game.balance(ANA);
    game.turn = BIA;
    game.visit(mine);
    assert!(game.balance(ANA) > cash);
}
