use sa_domain::{LoanId, MoneyError, ProposalId};

use super::*;
use crate::{Debt, LoanProposal, RuleError};

fn debt_of(game: &Game) -> Debt {
    match game.phase {
        Phase::AwaitingPayment { debt } => debt,
        other => panic!("expected a debt, got {other:?}"),
    }
}

/// Ana is at a street of Bia's and has almost nothing.
fn unpaid_rent() -> (Game, Money) {
    let mut game = table();
    let street = street(7, 2);
    game.give(BIA, &[street]);
    game.set_cash(ANA, 1);
    let rent = game.rent(street);
    game.visit(street);
    assert_eq!(debt_of(&game).amount, rent);
    assert_eq!(debt_of(&game).property, Some(street));
    (game, rent)
}

fn lend(collateral: Option<PropertyId>) -> GameCommand {
    GameCommand::ProposeLoan {
        lender: BIA,
        borrower: ANA,
        principal: money(100_000),
        installments: 2,
        installment: money(60_000),
        collateral,
    }
}

/// Bia lent to Ana, who gave a street as collateral and is back in turn.
fn secured_loan() -> (Game, PropertyId) {
    let mut game = table();
    let street = street(0, 0);
    game.give(ANA, &[street]);
    game.run(BIA, lend(Some(street))).unwrap();
    let proposal = game.loan_proposals[0].id;
    let accept = GameCommand::AnswerLoan {
        proposal,
        accept: true,
    };
    game.run(ANA, accept).unwrap();
    (game, street)
}

#[test]
fn the_bank_lends_up_to_the_limit_and_collects_every_turn() {
    let mut game = table();
    for estate in [5, 6, 7] {
        game.give(ANA, &[0, 1, 2].map(|lot| street(estate, lot)));
    }
    game.set_cash(ANA, 2_500_000);
    let limit = game.credit(ANA).limit;
    let borrow = |amount, installments| GameCommand::Borrow {
        amount,
        installments,
    };
    let too_much = borrow(limit.checked_add(money(1)).unwrap(), 2);
    assert_eq!(game.run(ANA, too_much), Err(RuleError::CreditDenied.into()));
    let longest = game.content.rules.credit.max_installments;
    for wrong in [0, 1, longest + 1, 255] {
        let refused = Err(RuleError::InvalidInstallments.into());
        assert_eq!(game.run(ANA, borrow(money(1), wrong)), refused);
    }
    assert_eq!(
        game.run(BIA, borrow(money(1), 2)),
        Err(RuleError::NotYourTurn.into())
    );
    assert_eq!(
        game.run(ANA, borrow(Money::ZERO, 2)),
        Err(RuleError::InvalidAmount.into())
    );

    let (cash, worth) = (game.balance(ANA), game.net_worth(ANA));
    let events = game.run(ANA, borrow(money(500_000), 4)).unwrap();
    assert_eq!(
        events,
        [GameEvent::BankLoanTaken { player: ANA }],
        "no amount is public"
    );
    assert_eq!(game.balance(ANA), cash.checked_add(money(500_000)).unwrap());
    // 2% for each of the 4 installments.
    let loan = &game.view_for(ANA, T0).my_loans[0];
    assert_eq!((loan.installment, loan.remaining), (money(135_000), 4));
    assert_eq!(
        game.net_worth(ANA),
        worth.checked_sub(money(40_000)).unwrap()
    );
    assert!(game.credit(ANA).limit < limit);

    // One installment at the start of each of Ana's turns.
    let before = game.balance(ANA);
    let events = game.full_round();
    assert!(events.contains(&GameEvent::InstallmentPaid {
        player: ANA,
        creditor: None
    }));
    assert_eq!(
        game.balance(ANA),
        before.checked_sub(money(135_000)).unwrap()
    );
    for _ in 0..3 {
        game.full_round();
    }
    assert!(game.loans.is_empty());
    assert_eq!(
        game.balance(ANA),
        before.checked_sub(money(540_000)).unwrap()
    );
}

/// Everything the bank says about somebody.
fn credit_of(game: &Game, player: PlayerId) -> crate::CreditView {
    game.view_for(player, T0).my_credit
}

const fn borrow(amount: Money, installments: u8) -> GameCommand {
    GameCommand::Borrow {
        amount,
        installments,
    }
}

#[test]
fn the_bank_looks_at_the_properties_and_not_at_the_cash() {
    let mut game = table();
    let before = credit_of(&game, ANA);
    assert_eq!((before.tier.as_str(), before.name), ("regular", 50));
    game.set_cash(ANA, 9_000_000);
    assert_eq!(
        credit_of(&game, ANA),
        before,
        "money in the pocket is no guarantee"
    );
    let home = street(7, 2);
    game.give(ANA, &[home]);
    let after = credit_of(&game, ANA);
    assert_eq!(after.power, game.bank_price(home).unwrap());
    let share = game.content.rules.credit.tiers[1].power;
    let more = after.power.scale(share).unwrap();
    assert_eq!(after.limit, before.limit.checked_add(more).unwrap());

    // What is owed to friends counts too, and collateral already answers for that loan.
    game.run(BIA, lend(Some(home))).unwrap();
    let proposal = game.loan_proposals[0].id;
    let accept = GameCommand::AnswerLoan {
        proposal,
        accept: true,
    };
    game.run(ANA, accept).unwrap();
    let tied = credit_of(&game, ANA);
    assert_eq!((tied.power, tied.owed), (Money::ZERO, money(120_000)));
    assert!(tied.limit.is_zero());
}

#[test]
fn only_a_good_name_borrows_more_than_the_properties_are_worth() {
    let mut game = table();
    game.give(ANA, &[street(7, 0), street(7, 1), street(7, 2)]);
    let limits: Vec<_> = [0, 29, 30, 69, 70, 89, 90, 100]
        .into_iter()
        .map(|name| {
            game.player_mut(ANA).unwrap().name = name;
            let credit = credit_of(&game, ANA);
            (credit.tier, credit.limit, credit.rate_bps, credit.power)
        })
        .collect();
    for pair in limits.chunks(2) {
        assert_eq!(pair[0], pair[1], "the same tier from end to end");
    }
    let steps: Vec<_> = limits.iter().step_by(2).collect();
    assert!(steps.is_sorted_by(|one, next| one.1 < next.1 && one.2 > next.2));
    assert!(
        steps[2].1 < steps[2].3,
        "good is still under the properties"
    );
    assert!(steps[3].1 > steps[3].3, "great goes over them");
}

#[test]
fn the_bank_makes_people_wait_between_loans() {
    let mut game = table();
    game.run(ANA, borrow(money(10_000), 2)).unwrap();
    let again = borrow(money(1_000), 2);
    let busy = credit_of(&game, ANA);
    assert_eq!(busy.refusal.as_deref(), Some("too_many_loans"));
    assert!(busy.limit.is_zero() && busy.offers.is_empty());
    assert_eq!(
        game.run(ANA, again.clone()),
        Err(RuleError::TooManyLoans.into())
    );

    // Paying everything at once does not open the door before the time.
    let loan = game.loans[0].id;
    let pay = GameCommand::PayAhead {
        loan,
        installments: 2,
    };
    game.run(ANA, pay).unwrap();
    let wait = game.content.rules.credit.tiers[1].wait_rounds;
    let round = game.round;
    for passed in 0..wait {
        let credit = credit_of(&game, ANA);
        assert_eq!(
            credit.refusal.as_deref(),
            Some("credit_too_soon"),
            "{passed}"
        );
        assert_eq!(credit.next_round, Some(round + wait));
        assert_eq!(
            game.run(ANA, again.clone()),
            Err(RuleError::CreditTooSoon.into())
        );
        game.full_round();
    }
    assert_eq!(credit_of(&game, ANA).refusal, None);
    game.run(ANA, again).unwrap();
}

#[test]
fn the_name_goes_up_by_paying_and_falls_faster_by_not_paying() {
    let rules = Content::embedded().unwrap().rules.credit.name;
    let mut game = table();
    game.give(ANA, &[street(7, 0), street(7, 1), street(7, 2)]);
    let name = |game: &Game| credit_of(game, ANA).name;
    game.run(ANA, borrow(rules.counts_from, 3)).unwrap();
    // Paid before the time: it frees the debt, but proves nothing.
    let loan = game.loans[0].id;
    let ahead = GameCommand::PayAhead {
        loan,
        installments: 1,
    };
    game.run(ANA, ahead).unwrap();
    assert_eq!(name(&game), rules.start);
    game.full_round();
    assert_eq!(name(&game), rules.start + rules.on_time);

    game.set_cash(ANA, 0);
    let events = game.full_round();
    assert!(events.contains(&GameEvent::InstallmentLate { player: ANA }));
    let stained = rules.start + rules.on_time - rules.late;
    assert_eq!(name(&game), stained);
    game.set_cash(ANA, 900_000);
    game.run(ANA, GameCommand::PayDebt).unwrap();
    assert_eq!(
        game.phase,
        Phase::AwaitingRoll,
        "the turn goes on from where it stopped"
    );
    assert_eq!(name(&game), stained, "late is late");
    assert_eq!(credit_of(&game, BIA).name, rules.start);
}

#[test]
fn small_loans_and_loans_of_friends_do_not_improve_the_name() {
    let mut game = table();
    let start = game.content.rules.credit.name.start;
    game.run(ANA, borrow(money(10_000), 2)).unwrap();
    game.run(BIA, lend(None)).unwrap();
    let proposal = game.loan_proposals[0].id;
    let accept = GameCommand::AnswerLoan {
        proposal,
        accept: true,
    };
    game.run(ANA, accept).unwrap();
    game.full_round();
    game.full_round();
    assert!(game.loans.is_empty());
    assert_eq!(credit_of(&game, ANA).name, start);
}

#[test]
fn losing_the_collateral_stains_the_name_even_with_friends() {
    let (mut game, _) = secured_loan();
    let rules = game.content.rules.credit.name;
    game.set_cash(ANA, 0);
    game.full_round();
    game.run(BIA, GameCommand::Foreclose).unwrap();
    let credit = credit_of(&game, ANA);
    assert_eq!(credit.name, rules.start - rules.late - rules.foreclosed);
    assert_eq!(credit.tier, "bad");
    assert!(credit.limit.is_zero(), "no name and no street, no money");
}

#[test]
fn a_private_loan_needs_both_signatures() {
    let mut game = table();
    let answer = |proposal, accept| GameCommand::AnswerLoan { proposal, accept };
    assert_eq!(
        game.run(CAIO, lend(None)),
        Err(RuleError::NotYourCredit.into())
    );
    let events = game.run(BIA, lend(None)).unwrap();
    let GameEvent::LoanProposed { proposal, .. } = events[0] else {
        panic!("{events:?}")
    };
    // Neither the proposer nor a stranger can sign for Ana.
    for intruder in [BIA, CAIO] {
        let refused = game.run(intruder, answer(proposal, true));
        assert_eq!(refused, Err(RuleError::NotYourCredit.into()));
    }
    let cash = game.balance(BIA);
    let events = game.run(ANA, answer(proposal, true)).unwrap();
    assert_eq!(
        events,
        [GameEvent::LoanSigned {
            lender: BIA,
            borrower: ANA
        }]
    );
    assert_eq!(game.balance(BIA), cash.checked_sub(money(100_000)).unwrap());
    // The credit is worth what it will pay back.
    assert_eq!(
        game.net_worth(BIA),
        cash.checked_add(money(20_000)).unwrap()
    );
    let again = game.run(ANA, answer(proposal, true));
    assert_eq!(again, Err(RuleError::UnknownProposal.into()));

    // Only the two sides know about it.
    assert_eq!(
        game.view_for(ANA, T0).my_loans,
        game.view_for(BIA, T0).my_loans
    );
    assert!(game.view_for(CAIO, T0).my_loans.is_empty());
}

#[test]
fn a_lender_without_the_money_is_never_exposed() {
    let mut game = table();
    let ask = |by| (by, lend(None));
    let (actor, command) = ask(ANA);
    game.run(actor, command.clone()).unwrap();
    game.run(actor, command).unwrap();
    game.set_cash(BIA, 5);
    // Bia learns about her own cash. Ana, who asked, learned nothing.
    let proposal = game.loan_proposals[0].id;
    let accept = |proposal| GameCommand::AnswerLoan {
        proposal,
        accept: true,
    };
    assert_eq!(
        game.run(BIA, accept(proposal)),
        Err(MoneyError::Insufficient.into())
    );

    // Bia offers while she has money, spends it and Ana accepts too late.
    game.set_cash(BIA, 100_000);
    game.run(BIA, lend(None)).unwrap();
    game.set_cash(BIA, 5);
    let proposal = game.loan_proposals[2].id;
    let events = game.run(ANA, accept(proposal)).unwrap();
    assert_eq!(events, [GameEvent::LoanExpired { proposal }]);
    assert!(game.loans.is_empty());
}

#[test]
fn proposals_can_be_refused_withdrawn_and_are_limited() {
    let mut game = table();
    for _ in 0..3 {
        game.run(BIA, lend(None)).unwrap();
    }
    assert_eq!(
        game.run(BIA, lend(None)),
        Err(RuleError::TooManyOffers.into())
    );
    let ids: Vec<ProposalId> = game.loan_proposals.iter().map(|it| it.id).collect();
    let refuse = GameCommand::AnswerLoan {
        proposal: ids[0],
        accept: false,
    };
    game.run(ANA, refuse).unwrap();
    let withdraw = GameCommand::WithdrawLoan { proposal: ids[1] };
    assert_eq!(
        game.run(ANA, withdraw.clone()),
        Err(RuleError::NotYourCredit.into())
    );
    // An offer stands for a whole lap. Only then may it be taken back.
    assert_eq!(
        game.run(BIA, withdraw.clone()),
        Err(RuleError::MustHonor.into())
    );
    game.full_round();
    game.run(BIA, withdraw).unwrap();
    assert_eq!(game.loan_proposals.len(), 1);
    assert_eq!(game.balance(ANA), game.balance(CAIO));
}

#[test]
fn collateral_cannot_be_sold_or_promised_twice() {
    let (mut game, street) = secured_loan();
    let refused = Err(RuleError::Mortgaged.into());
    assert_eq!(game.run(BIA, lend(Some(street))), refused);
    let mut terms = sa_contracts::Terms::default();
    terms.receives.properties.insert(street);
    let offer = GameCommand::PublishOffer { owner: ANA, terms };
    assert_eq!(game.run(CAIO, offer), refused);

    // Paying everything frees the street.
    game.full_round();
    game.full_round();
    assert!(!game.is_mortgaged(street));
}

#[test]
fn signing_a_loan_expires_offers_and_proposals_over_the_collateral() {
    let mut game = table();
    let street = street(0, 0);
    game.give(ANA, &[street]);
    let mut terms = sa_contracts::Terms::default();
    terms.receives.properties.insert(street);
    game.run(CAIO, GameCommand::PublishOffer { owner: ANA, terms })
        .unwrap();
    game.run(BIA, lend(Some(street))).unwrap();
    game.run(BIA, lend(Some(street))).unwrap();
    let proposal = game.loan_proposals[0].id;
    let accept = GameCommand::AnswerLoan {
        proposal,
        accept: true,
    };
    let events = game.run(ANA, accept).unwrap();
    assert!(matches!(
        events[..],
        [
            GameEvent::LoanSigned { .. },
            GameEvent::NegotiationClosed { .. },
            GameEvent::LoanExpired { .. }
        ]
    ));
    assert!(game.negotiations.is_empty() && game.loan_proposals.is_empty());
}

#[test]
fn a_street_in_dispute_cannot_become_collateral() {
    let mut game = table();
    let street = street(0, 0);
    game.give(ANA, &[street]);
    let mut terms = sa_contracts::Terms::default();
    terms.receives.properties.insert(street);
    game.run(BIA, lend(Some(street))).unwrap();
    game.run(CAIO, GameCommand::PublishOffer { owner: ANA, terms })
        .unwrap();
    let negotiation = game.negotiations[0].id();
    let sell = GameCommand::AcceptOffer {
        negotiation,
        version: 1,
    };
    game.run(ANA, sell).unwrap();
    let proposal = game.loan_proposals[0].id;
    let escape = GameCommand::AnswerLoan {
        proposal,
        accept: true,
    };
    assert_eq!(game.run(ANA, escape), Err(RuleError::WindowOpen.into()));
}

#[test]
fn an_unpaid_secured_installment_can_be_foreclosed() {
    let (mut game, street) = secured_loan();
    game.set_cash(ANA, 0);
    game.full_round();
    assert_eq!(debt_of(&game).loan, Some(game.loans[0].id));
    let refused = game.run(CAIO, GameCommand::Foreclose);
    assert_eq!(refused, Err(RuleError::NotYourCredit.into()));
    let mut surrender = game.clone();
    let events = game.run(BIA, GameCommand::Foreclose).unwrap();
    let foreclosed = GameEvent::Foreclosed {
        creditor: Some(BIA),
        debtor: ANA,
        property: street,
    };
    assert_eq!(events, std::slice::from_ref(&foreclosed));
    assert_eq!(game.title(street).unwrap().owner, Some(BIA));
    assert!(
        game.loans.is_empty(),
        "the whole loan is settled, not only the installment"
    );
    assert_eq!(game.phase, Phase::AwaitingRoll);

    // Giving up only costs the collateral. Ana stays in the match.
    let events = surrender.run(ANA, GameCommand::DeclareBankruptcy).unwrap();
    assert_eq!(events, [foreclosed]);
    assert!(surrender.is_active(ANA));
    assert_eq!(surrender, game);
}

#[test]
fn the_creditor_can_reduce_or_forgive_a_rent() {
    let (mut game, rent) = unpaid_rent();
    let forgive = |amount| GameCommand::ForgiveDebt { amount };
    assert_eq!(
        game.run(CAIO, forgive(money(1))),
        Err(RuleError::NotYourCredit.into())
    );
    let more = rent.checked_add(money(1)).unwrap();
    for wrong in [Money::ZERO, more] {
        assert_eq!(
            game.run(BIA, forgive(wrong)),
            Err(RuleError::InvalidAmount.into())
        );
    }
    let left = money(1);
    game.run(BIA, forgive(rent.checked_sub(left).unwrap()))
        .unwrap();
    assert_eq!(debt_of(&game).amount, left);
    let mut paid = game.clone();
    paid.run(ANA, GameCommand::PayDebt).unwrap();
    assert_eq!(paid.balance(ANA), Money::ZERO);

    game.run(BIA, forgive(left)).unwrap();
    assert_eq!(game.phase, Phase::AwaitingEndTurn);
    assert_eq!(game.balance(ANA), money(1));
}

#[test]
fn a_rent_can_be_paid_in_installments_without_interest() {
    let (mut game, rent) = unpaid_rent();
    let answer = |accept| GameCommand::AnswerInstallments { accept };
    assert_eq!(
        game.run(BIA, answer(true)),
        Err(RuleError::WrongPhase.into())
    );
    let propose = GameCommand::ProposeInstallments { installments: 3 };
    game.run(ANA, propose.clone()).unwrap();
    assert_eq!(debt_of(&game).proposed_installments, Some(3));
    game.run(BIA, answer(false)).unwrap();
    assert_eq!(debt_of(&game).proposed_installments, None);
    game.run(ANA, propose).unwrap();
    let events = game.run(BIA, answer(true)).unwrap();
    assert_eq!(
        events,
        [GameEvent::InstallmentsAgreed {
            creditor: BIA,
            debtor: ANA
        }]
    );
    assert_eq!(game.phase, Phase::AwaitingEndTurn);

    game.set_cash(ANA, 2_000_000);
    let (ana, bia) = (game.balance(ANA), game.balance(BIA));
    for _ in 0..3 {
        game.full_round();
    }
    assert!(game.loans.is_empty());
    assert_eq!(game.balance(ANA), ana.checked_sub(rent).unwrap());
    assert_eq!(game.balance(BIA), bia.checked_add(rent).unwrap());
}

#[test]
fn the_bank_does_not_negotiate() {
    let mut game = table();
    game.set_cash(ANA, 0);
    let tax = game.content.board.spaces.len() - 1;
    game.land(tax);
    assert_eq!(debt_of(&game).creditor, None);
    let propose = GameCommand::ProposeInstallments { installments: 2 };
    assert_eq!(
        game.run(ANA, propose),
        Err(RuleError::BankNeverNegotiates.into())
    );
}

#[test]
fn several_installments_are_settled_one_at_a_time() {
    let mut game = table();
    for _ in 0..2 {
        game.run(BIA, lend(None)).unwrap();
        let proposal = game.loan_proposals[0].id;
        game.run(
            ANA,
            GameCommand::AnswerLoan {
                proposal,
                accept: true,
            },
        )
        .unwrap();
    }
    // Enough for the first installment only.
    game.set_cash(ANA, 60_000);
    let events = game.full_round();
    let paid = GameEvent::InstallmentPaid {
        player: ANA,
        creditor: Some(BIA),
    };
    assert!(events.contains(&paid));
    assert_eq!(debt_of(&game).loan, Some(game.loans[1].id));
    assert_eq!(debt_of(&game).amount, money(60_000));
    // Forgiving an installment reduces the loan by the same amount.
    game.run(
        BIA,
        GameCommand::ForgiveDebt {
            amount: money(60_000),
        },
    )
    .unwrap();
    assert_eq!(game.phase, Phase::AwaitingRoll);
    assert_eq!(game.owed_by(ANA), money(120_000));
}

#[test]
fn bankruptcy_moves_credits_to_the_bank_and_erases_debts() {
    let (mut game, _) = unpaid_rent();
    let loan = |id, lender, borrower| sa_economy::Loan {
        id: LoanId(id),
        lender,
        borrower,
        installment: money(10),
        balance: money(100),
        collateral: None,
        builds_name: false,
    };
    game.loans = vec![loan(90, Some(CAIO), ANA), loan(91, Some(ANA), CAIO)];
    game.run(BIA, lend(None)).unwrap();
    let events = game.run(ANA, GameCommand::DeclareBankruptcy).unwrap();
    assert!(events.contains(&GameEvent::PlayerBankrupt { player: ANA }));
    assert_eq!(game.loans, [loan(91, None, CAIO)]);
    assert_eq!(game.loan_proposals, Vec::<LoanProposal>::new());
}

/// A lap takes about six turns, so a shorter term asks for the money before the next salary.
#[test]
fn a_loan_of_the_bank_may_last_two_laps_and_the_salary_covers_a_modest_one() {
    let game = table();
    let rules = &game.content.rules;
    let months = rules.credit.max_installments;
    assert!(months >= 12);
    let credit = game.credit(ANA);
    let smallest = credit.offers.iter().filter(|it| it.installments == months);
    let six_turns = smallest.map(|it| it.installment.cents() * 6).min().unwrap();
    assert!(six_turns <= rules.salary.cents(), "{six_turns}");
}

#[test]
fn the_offers_of_the_bank_are_exactly_what_it_charges() {
    let mut game = table();
    game.set_cash(ANA, 1_234_567);
    let credit = game.credit(ANA);
    let rules = &game.content.rules.credit;
    let terms = rules.max_installments - rules.min_installments + 1;
    assert_eq!(credit.offers.len(), 4 * usize::from(terms));
    for offer in &credit.offers {
        assert_eq!(
            offer.amount.cents() % 100_000,
            0,
            "whole thousands of reais"
        );
        assert!(offer.amount <= credit.limit);
        let mut game = game.clone();
        let (amount, installments) = (offer.amount, offer.installments);
        game.run(
            ANA,
            GameCommand::Borrow {
                amount,
                installments,
            },
        )
        .unwrap();
        let loan = &game.view_for(ANA, T0).my_loans[0];
        assert_eq!(loan.installment, offer.installment);
        assert_eq!(loan.remaining, u32::from(installments));
    }
    game.player_mut(ANA).unwrap().name = 0;
    let broke = game.credit(ANA);
    assert!(broke.limit.is_zero() && broke.offers.is_empty());
}

#[test]
fn the_estate_of_the_bankrupt_pays_every_creditor_in_proportion() {
    let mut game = table();
    let home = street(3, 0);
    game.give(ANA, &[home]);
    let lend = |lender, principal| GameCommand::ProposeLoan {
        lender,
        borrower: ANA,
        principal,
        installments: 2,
        installment: principal,
        collateral: None,
    };
    for (lender, principal) in [(BIA, money(100_000)), (CAIO, money(300_000))] {
        game.run(lender, lend(lender, principal)).unwrap();
        let proposal = game.loan_proposals[0].id;
        let accept = GameCommand::AnswerLoan {
            proposal,
            accept: true,
        };
        game.run(ANA, accept).unwrap();
    }
    game.set_cash(ANA, 10_000);
    let before = [BIA, CAIO].map(|id| game.balance(id));
    let raised = money(10_000)
        .checked_add(game.bank_price(home).unwrap())
        .unwrap();

    // The tax is what finally breaks Ana: three creditors, the bank among them.
    let tax = game.content.board.spaces.len() - 1;
    game.land(tax);
    let Phase::AwaitingPayment { debt } = game.phase else {
        panic!("Ana should owe the tax");
    };
    let events = game.run(ANA, GameCommand::DeclareBankruptcy).unwrap();
    let total = debt.amount.cents() + money(800_000).cents();
    let part = |owed: Money| {
        let cents = i128::from(owed.cents()) * i128::from(raised.cents()) / i128::from(total);
        Money::from_cents(i64::try_from(cents).unwrap()).unwrap()
    };
    let paid = |creditor, owed| GameEvent::EstatePaid {
        player: ANA,
        creditor,
        amount: part(owed),
    };
    assert_eq!(events[0], GameEvent::PlayerBankrupt { player: ANA });
    assert_eq!(
        events[1..4],
        [
            paid(None, debt.amount),
            paid(Some(BIA), money(200_000)),
            paid(Some(CAIO), money(600_000)),
        ]
    );
    let after = [BIA, CAIO].map(|id| game.balance(id));
    assert_eq!(
        after[0],
        before[0].checked_add(part(money(200_000))).unwrap()
    );
    assert_eq!(
        after[1],
        before[1].checked_add(part(money(600_000))).unwrap()
    );
    assert_eq!(game.title(home).unwrap().owner, None);
    assert!(game.loans.is_empty());
}

#[test]
fn an_estate_worth_more_than_the_debts_pays_them_in_full_and_no_more() {
    let mut game = table();
    let [cheap, dear] = [street(0, 0), street(7, 2)];
    game.give(ANA, &[dear]);
    game.give(BIA, &[cheap]);
    game.set_cash(ANA, 0);
    let before = game.balance(BIA);
    game.visit(cheap);
    let Phase::AwaitingPayment { debt } = game.phase else {
        panic!("Ana should owe the rent");
    };
    game.run(ANA, GameCommand::DeclareBankruptcy).unwrap();
    assert_eq!(game.balance(BIA), before.checked_add(debt.amount).unwrap());
}

#[test]
fn installments_may_be_paid_before_the_time_and_free_the_collateral() {
    let (mut game, street) = secured_loan();
    let loan = game.loans[0];
    let pay = |installments| GameCommand::PayAhead {
        loan: loan.id,
        installments,
    };
    let not_mine = Err(RuleError::NotYourDebt.into());
    assert_eq!(
        game.clone().run(BIA, pay(1)),
        Err(RuleError::NotYourTurn.into())
    );
    let strange = GameCommand::PayAhead {
        loan: LoanId(999),
        installments: 1,
    };
    assert_eq!(game.run(ANA, strange), not_mine);
    let left = u8::try_from(loan.remaining()).unwrap();
    for wrong in [0, left + 1] {
        let refused = Err(RuleError::InvalidInstallments.into());
        assert_eq!(game.run(ANA, pay(wrong)), refused);
    }

    let (ana, bia) = (game.balance(ANA), game.balance(BIA));
    let events = game.run(ANA, pay(1)).unwrap();
    let paid = |settled| GameEvent::LoanPaidAhead {
        player: ANA,
        creditor: Some(BIA),
        settled,
    };
    assert_eq!(events, [paid(false)], "no amount is public");
    assert_eq!(
        game.balance(ANA),
        ana.checked_sub(loan.installment).unwrap()
    );
    assert_eq!(
        game.balance(BIA),
        bia.checked_add(loan.installment).unwrap()
    );
    assert_eq!(game.loans[0].remaining(), u32::from(left) - 1);
    assert!(game.is_mortgaged(street));

    game.set_cash(ANA, 0);
    let broke = Err(sa_domain::MoneyError::Insufficient.into());
    assert_eq!(game.run(ANA, pay(1)), broke);
    game.set_cash(ANA, 5_000_000);
    assert_eq!(game.run(ANA, pay(left - 1)).unwrap(), [paid(true)]);
    assert!(game.loans.is_empty() && !game.is_mortgaged(street));
    // Nothing else falls due.
    let before = game.balance(ANA);
    game.full_round();
    assert_eq!(game.balance(ANA), before);
}

#[test]
fn everybody_sees_the_own_bills_even_the_ones_that_wait_for_the_turn() {
    let mut game = table();
    game.set_cash(BIA, 10);
    // Bia is not in turn and cannot pay now.
    game.draw("vaquinha_de_aniversario");
    let bills = |game: &Game, who| game.view_for(who, T0).my_bills;
    let owed = bills(&game, BIA);
    assert_eq!((owed.len(), owed[0].creditor), (1, Some(ANA)));
    assert!(bills(&game, ANA).is_empty() && bills(&game, CAIO).is_empty());

    let (unpaid, rent) = unpaid_rent();
    let owed = bills(&unpaid, ANA);
    assert_eq!((owed.len(), owed[0].amount), (1, rent));
    assert!(owed[0].property.is_some());
}
