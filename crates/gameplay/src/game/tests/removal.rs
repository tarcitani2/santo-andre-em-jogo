use sa_domain::LoanId;
use sa_economy::Loan;

use super::*;
use crate::{Debt, FinishReason, RuleError};

#[test]
fn whoever_is_voted_out_leaves_nothing_behind_and_owes_nothing() {
    let mut game = table();
    let (mine, theirs) = (street(0, 0), street(1, 0));
    game.give(BIA, &[mine]);
    game.give(CAIO, &[theirs]);
    game.titles[theirs.index()].shares.insert(BIA, 1_000);
    game.deal(BIA, "propaganda");
    let loan = |id, lender, borrower| Loan {
        id: LoanId(id),
        lender: Some(lender),
        borrower,
        installment: money(10),
        balance: money(100),
        collateral: None,
        builds_name: false,
    };
    game.loans = vec![loan(90, CAIO, BIA), loan(91, BIA, CAIO)];
    let others = (game.balance(ANA), game.balance(CAIO));
    let events = game.remove_player(BIA).unwrap();
    assert_eq!(events, [GameEvent::PlayerRemoved { player: BIA }]);
    game.check_invariants().unwrap();
    assert_eq!(game.balance(BIA), Money::ZERO);
    assert_eq!(
        (game.balance(ANA), game.balance(CAIO)),
        others,
        "nobody profits"
    );
    assert_eq!(game.title(mine).unwrap().owner, None);
    assert!(game.title(theirs).unwrap().shares.is_empty());
    assert_eq!(
        game.loans,
        [Loan {
            lender: None,
            ..loan(91, CAIO, CAIO)
        }]
    );
    let view = &game.view_for(ANA, T0).players[1];
    assert!(view.removed && view.bankrupt && view.cards == 0);
    assert_eq!(game.turn, ANA, "the turn of the others goes on");

    assert_eq!(game.remove_player(BIA), Err(RuleError::OutOfMatch.into()));
    game.phase = Phase::AwaitingEndTurn;
    game.run(ANA, GameCommand::EndTurn).unwrap();
    assert_eq!(game.turn, CAIO);
}

#[test]
fn removing_the_player_in_turn_passes_the_turn() {
    let mut game = table();
    game.set_cash(ANA, 0);
    game.land(39);
    assert!(matches!(game.phase, Phase::AwaitingPayment { .. }));
    let events = game.remove_player(ANA).unwrap();
    assert!(events.contains(&GameEvent::TurnStarted { player: BIA }));
    assert_eq!(game.phase, Phase::AwaitingRoll);
    let events = game.remove_player(CAIO).unwrap();
    let last = events.last().unwrap();
    assert!(matches!(
        last,
        GameEvent::MatchFinished {
            winner: BIA,
            reason: FinishReason::LastStanding,
            ..
        }
    ));
    assert_eq!(
        game.remove_player(BIA),
        Err(RuleError::MatchFinished.into())
    );
}

#[test]
fn a_rent_owed_to_who_was_removed_goes_to_the_bank() {
    let mut game = table();
    let theirs = street(7, 0);
    game.give(BIA, &[theirs]);
    game.set_cash(ANA, 0);
    game.visit(theirs);
    game.run(ANA, GameCommand::ProposeInstallments { installments: 2 })
        .unwrap();
    let Phase::AwaitingPayment { debt } = game.phase else {
        panic!("{:?}", game.phase)
    };
    game.remove_player(BIA).unwrap();
    let expected = Debt {
        property: Some(theirs),
        ..Debt::to(None, debt.amount)
    };
    assert_eq!(game.phase, Phase::AwaitingPayment { debt: expected });
}

#[test]
fn a_skipped_turn_loses_the_purchase_and_keeps_the_debt() {
    let mut game = table();
    game.visit(street(0, 0));
    let events = game.skip_turn().unwrap();
    assert_eq!(events[0], GameEvent::TurnSkipped { player: ANA });
    assert_eq!((game.turn, game.phase), (BIA, Phase::AwaitingRoll));
    assert_eq!(game.title(street(0, 0)).unwrap().owner, None);

    // Not deciding is no way out of a debt: it comes back with the turn.
    let mut game = table();
    game.set_cash(ANA, 0);
    let tax = game.content.board.spaces.len() - 1;
    game.land(tax);
    let owed = game.phase;
    assert!(matches!(owed, Phase::AwaitingPayment { .. }));
    game.skip_turn().unwrap();
    game.check_invariants().unwrap();
    for _ in 0..2 {
        game.skip_turn().unwrap();
    }
    assert_eq!((game.turn, game.phase), (ANA, owed));
}
