use sa_domain::LoanId;
use sa_economy::Loan;

use super::super::removal::FORCED_DEBT_MS;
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
fn a_skipped_turn_loses_the_purchase_and_never_skips_a_debt() {
    let mut game = table();
    game.visit(street(0, 0));
    let events = game.skip_turn(T0).unwrap();
    assert_eq!(events[0], GameEvent::TurnSkipped { player: ANA });
    assert_eq!((game.turn, game.phase), (BIA, Phase::AwaitingRoll));
    assert_eq!(game.title(street(0, 0)).unwrap().owner, None);

    // Without enough cash or properties, a skipped debt bankrupts immediately.
    let mut game = table();
    game.set_cash(ANA, 0);
    let tax = game.content.board.spaces.len() - 1;
    game.land(tax);
    assert!(matches!(game.phase, Phase::AwaitingPayment { .. }));
    let events = game.skip_turn(T0).unwrap();
    assert!(events.contains(&GameEvent::PlayerBankrupt { player: ANA }));
    assert!(!events.contains(&GameEvent::TurnSkipped { player: ANA }));
    assert!(game.player(ANA).unwrap().is_out);
    assert_eq!((game.turn, game.phase), (BIA, Phase::AwaitingRoll));
    game.check_invariants().unwrap();
}

#[test]
fn skipping_a_debt_that_cash_covers_pays_immediately_and_passes_turn() {
    let mut game = table();
    let theirs = street(7, 0);
    game.give(BIA, &[theirs]);
    game.set_cash(ANA, 0);
    game.visit(theirs);
    let Phase::AwaitingPayment { debt } = game.phase else {
        panic!("{:?}", game.phase)
    };
    let bia_before = game.balance(BIA);
    // Cash arrived before the vote settled (e.g. a friend helped).
    game.set_cash(ANA, debt.amount.cents() / 100 + 100);
    let events = game.skip_turn(T0).unwrap();
    assert_eq!(events[0], GameEvent::TurnSkipped { player: ANA });
    assert!(events.contains(&GameEvent::ObligationPaid {
        player: ANA,
        creditor: Some(BIA),
        amount: debt.amount,
    }));
    assert_eq!(
        game.balance(BIA),
        bia_before.checked_add(debt.amount).unwrap()
    );
    assert_eq!((game.turn, game.phase), (BIA, Phase::AwaitingRoll));
    assert_eq!(game.debt_deadline(), None);
    game.check_invariants().unwrap();
}

#[test]
fn skipping_a_debt_with_enough_properties_forces_sale_or_bankruptcy() {
    let mut game = table();
    let theirs = street(7, 0);
    let mine = street(7, 1);
    game.give(BIA, &[theirs]);
    game.give(ANA, &[mine]);
    game.set_cash(ANA, 0);
    game.visit(theirs);
    let Phase::AwaitingPayment { debt } = game.phase else {
        panic!("{:?}", game.phase)
    };
    let proceeds = game.bank_proceeds(ANA, mine).unwrap();
    assert!(proceeds >= debt.amount);

    let events = game.skip_turn(T0).unwrap();
    assert_eq!(
        events,
        [GameEvent::DebtForced {
            player: ANA,
            creditor: debt.creditor,
            amount: debt.amount,
        }]
    );
    assert_eq!(game.turn, ANA);
    assert_eq!(game.debt_deadline(), Some(T0.plus(FORCED_DEBT_MS)));
    let view = game.view_for(ANA, T0);
    assert_eq!(view.debt_deadline_ms, Some(FORCED_DEBT_MS));
    assert_eq!(view.properties[mine.index()].bank_proceeds, Some(proceeds));

    // Cannot ask for installments or trigger a second skip while forced.
    assert_eq!(
        game.run(ANA, GameCommand::ProposeInstallments { installments: 2 }),
        Err(RuleError::WrongPhase.into())
    );
    assert_eq!(game.skip_turn(T0), Err(RuleError::WrongPhase.into()));
    game.check_invariants().unwrap();

    // Selling the property and paying clears the deadline and continues play.
    let mut paid = game.clone();
    paid.run(ANA, GameCommand::SellProperty { property: mine })
        .unwrap();
    paid.run(ANA, GameCommand::PayDebt).unwrap();
    assert_eq!(paid.debt_deadline(), None);
    assert_eq!(paid.phase, Phase::AwaitingEndTurn);
    paid.check_invariants().unwrap();

    // Declaring bankruptcy directly during the window works and clears the deadline.
    let mut quit = game.clone();
    let events = quit.run(ANA, GameCommand::DeclareBankruptcy).unwrap();
    assert!(events.contains(&GameEvent::PlayerBankrupt { player: ANA }));
    assert_eq!(quit.debt_deadline(), None);
    assert_eq!(quit.turn, BIA);
    quit.check_invariants().unwrap();

    // Staying AFK past the 60s window automatically bankrupts the debtor.
    assert!(game.advance(T0.plus(FORCED_DEBT_MS - 1)).is_empty());
    assert_eq!(game.turn, ANA);
    let events = game.advance(T0.plus(FORCED_DEBT_MS));
    assert!(events.contains(&GameEvent::PlayerBankrupt { player: ANA }));
    assert_eq!(game.debt_deadline(), None);
    assert_eq!(game.turn, BIA);
    game.check_invariants().unwrap();
}

#[test]
fn partner_share_and_jail_count_in_forced_liquidation_check() {
    // Partner share reduces proceeds below the debt: immediate bankruptcy.
    let mut shared = table();
    let mine = street(7, 1);
    shared.give(ANA, &[mine]);
    shared.titles[mine.index()].shares.insert(CAIO, 5_000);
    shared.set_cash(ANA, 0);
    let gross = shared.bank_price(mine).unwrap();
    let net = shared.bank_proceeds(ANA, mine).unwrap();
    let debt = Debt::to(Some(BIA), gross);
    shared.phase = Phase::AwaitingPayment { debt };
    assert!(gross >= debt.amount, "gross would cover without share");
    assert!(net < debt.amount, "net after share cannot cover debt");
    let events = shared.skip_turn(T0).unwrap();
    assert!(events.contains(&GameEvent::PlayerBankrupt { player: ANA }));
    assert_eq!(shared.turn, BIA);
    shared.check_invariants().unwrap();

    // A jailed player cannot sell properties to the bank: immediate bankruptcy.
    let mut jailed = table();
    let mine = street(7, 1);
    jailed.give(ANA, &[mine]);
    jailed.set_cash(ANA, 0);
    let tax = jailed.content.board.spaces.len() - 1;
    jailed.land(tax);
    jailed.send_to_jail(ANA, &mut Vec::new()).unwrap();
    assert_eq!(
        jailed.view_for(ANA, T0).properties[mine.index()].bank_proceeds,
        None
    );
    let events = jailed.skip_turn(T0).unwrap();
    assert!(events.contains(&GameEvent::PlayerBankrupt { player: ANA }));
    assert_eq!(jailed.turn, BIA);
    jailed.check_invariants().unwrap();
}
