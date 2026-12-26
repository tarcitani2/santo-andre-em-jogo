//! Acceptance scenarios. IDs such as T05 refer to the table in the design document.

use std::sync::Arc;

use crate::common::*;
use sa_contracts::ContractError;
use sa_domain::{LogicalTime, Money, MoneyError, NegotiationId, OfferId, PlayerId, PropertyId};
use sa_gameplay::{
    CloseReason, Content, Game, GameCommand, GameError, GameEvent, Goals, Phase, RuleError,
};

const DEAL: NegotiationId = NegotiationId(1);

/// A four-player match in which someone already owns a street.
fn match_with_owner() -> (sa_gameplay::Game, PlayerId, PropertyId) {
    let mut game = new_game(4, 11);
    let has_owner =
        |game: &sa_gameplay::Game| (0..4).any(|id| !owned_by(game, PlayerId(id)).is_empty());
    play_until(&mut game, has_owner);
    let owner = (0..4)
        .map(PlayerId)
        .find(|&id| !owned_by(&game, id).is_empty())
        .unwrap();
    let property = owned_by(&game, owner)[0];
    (game, owner, property)
}

fn others(owner: PlayerId) -> [PlayerId; 3] {
    let mut rest = (0..4).map(PlayerId).filter(|&id| id != owner);
    std::array::from_fn(|_| rest.next().unwrap())
}

#[test]
fn t02_declining_keeps_the_street_with_the_bank() {
    let mut game = new_game(2, 3);
    play_until(&mut game, |game| {
        matches!(game.phase(), Phase::AwaitingPurchase { .. })
    });
    let Phase::AwaitingPurchase { property } = game.phase() else {
        unreachable!()
    };
    let (actor, cash) = (game.turn(), game.balance(game.turn()));
    game.handle(actor, GameCommand::DeclinePurchase, T0)
        .unwrap();
    assert_eq!(owner_of(&game, property), None);
    assert_eq!(game.balance(actor), cash);
    assert!(game.negotiations().is_empty(), "no auction starts");
}

#[test]
fn only_the_player_in_turn_can_move() {
    let mut game = new_game(2, 1);
    let refused = game.handle(PlayerId(1), GameCommand::RollDice, T0);
    assert_eq!(refused, Err(RuleError::NotYourTurn.into()));
    let stranger = game.handle(PlayerId(5), GameCommand::RollDice, T0);
    assert_eq!(stranger, Err(RuleError::NotInMatch.into()));
    assert_eq!(
        game.handle(PlayerId(0), GameCommand::EndTurn, T0),
        Err(RuleError::WrongPhase.into())
    );
}

#[test]
fn t05_the_window_uses_the_server_clock_and_the_owner_decides() {
    let (mut game, owner, property) = match_with_owner();
    let [buyer, rival, late] = others(owner);
    let publish = GameCommand::PublishOffer {
        owner,
        terms: cash_offer(300_000, property),
    };
    game.handle(buyer, publish, T0).unwrap();
    game.handle(
        owner,
        GameCommand::AcceptOffer {
            negotiation: DEAL,
            version: 1,
        },
        T0,
    )
    .unwrap();
    assert_eq!(
        owner_of(&game, property),
        Some(owner),
        "nothing moves before the deadline"
    );

    let raise = GameCommand::Intervene {
        negotiation: DEAL,
        terms: cash_offer(350_000, property),
    };
    let in_time = LogicalTime(9_900);
    assert!(game.advance(in_time).is_empty());
    game.handle(rival, raise.clone(), in_time).unwrap();

    let too_late = LogicalTime(24_900);
    assert!(
        game.advance(LogicalTime(24_899)).is_empty(),
        "a late cover leaves 15 seconds to answer"
    );
    let events = game.advance(too_late);
    assert_eq!(
        events,
        [GameEvent::DecisionPending {
            negotiation: DEAL,
            owner
        }]
    );
    assert_eq!(
        game.handle(late, raise, too_late),
        Err(ContractError::WindowClosed.into())
    );

    let before = game.balance(owner);
    let choice = GameCommand::ChooseOffer {
        negotiation: DEAL,
        offer: OfferId(1),
        version: 1,
    };
    game.handle(owner, choice, too_late).unwrap();
    assert_eq!(owner_of(&game, property), Some(rival));
    assert_eq!(
        game.balance(owner),
        before.checked_add(money(350_000)).unwrap()
    );
    game.check_invariants().unwrap();
}

#[test]
fn without_rivals_the_deal_closes_by_itself_once() {
    let (mut game, owner, property) = match_with_owner();
    let buyer = others(owner)[0];
    let publish = GameCommand::PublishOffer {
        owner,
        terms: cash_offer(300_000, property),
    };
    game.handle(buyer, publish, T0).unwrap();
    let accept = GameCommand::AcceptOffer {
        negotiation: DEAL,
        version: 1,
    };
    game.handle(owner, accept.clone(), T0).unwrap();
    let paid = game.balance(buyer);

    let deadline = game.next_deadline().unwrap();
    assert_eq!(deadline, LogicalTime(20_000));
    assert!(matches!(
        game.advance(deadline)[..],
        [GameEvent::DealClosed { .. }]
    ));
    assert!(game.advance(deadline).is_empty());
    assert_eq!(
        game.balance(buyer),
        paid.checked_sub(money(300_000)).unwrap()
    );
    // T06: repeating the acceptance cannot run the deal twice.
    assert_eq!(
        game.handle(owner, accept, deadline),
        Err(RuleError::UnknownNegotiation.into())
    );
}

#[test]
fn t06_money_spent_before_the_confirmation_does_not_undo_the_offer() {
    let (mut game, owner, property) = match_with_owner();
    let [buyer, rival, _] = others(owner);
    // The rival covers by one real, and the owner prefers the first one all the same.
    let cash = game.balance(buyer).min(game.balance(rival));
    let promised = cash.cents() / 100 - 1;
    let publish = GameCommand::PublishOffer {
        owner,
        terms: cash_offer(promised, property),
    };
    game.handle(buyer, publish, T0).unwrap();
    let accept = GameCommand::AcceptOffer {
        negotiation: DEAL,
        version: 1,
    };
    game.handle(owner, accept, T0).unwrap();
    let cover = GameCommand::Intervene {
        negotiation: DEAL,
        terms: cash_offer(promised + 1, property),
    };
    game.handle(rival, cover, T0).unwrap();
    game.advance(LogicalTime(20_000));

    // While the owner thinks, the buyer's cash shrinks: rolling is allowed again.
    play_until(&mut game, |game| game.balance(buyer) < money(promised));
    let (left, cash) = (game.balance(buyer), game.balance(owner));
    let choice = GameCommand::ChooseOffer {
        negotiation: DEAL,
        offer: OfferId(0),
        version: 1,
    };
    let events = game.handle(owner, choice, LogicalTime(40_000)).unwrap();
    assert!(matches!(events[0], GameEvent::DealClosed { .. }));
    let missing = money(promised).checked_sub(left).unwrap();
    let owed = GameEvent::DealOwed {
        player: buyer,
        creditor: owner,
        amount: missing,
    };
    assert_eq!(events[1], owed);
    // The street changes hands, everything that was in the pocket goes, and the rest is a debt.
    assert_eq!(owner_of(&game, property), Some(buyer));
    assert_eq!(game.balance(buyer), Money::ZERO);
    assert_eq!(game.balance(owner), cash.checked_add(left).unwrap());
    let bills = game.view_for(buyer, T0).my_bills;
    assert!(bills.iter().any(|it| it.amount == missing), "{bills:?}");
    game.check_invariants().unwrap();
}

#[test]
fn a_dispute_without_valid_offers_is_closed() {
    let (mut game, owner, property) = match_with_owner();
    let buyer = others(owner)[0];
    let all = game.balance(buyer).cents() / 100;
    for _ in 0..2 {
        let publish = GameCommand::PublishOffer {
            owner,
            terms: cash_offer(all, property),
        };
        game.handle(buyer, publish, T0).unwrap();
    }
    let accept = |negotiation| GameCommand::AcceptOffer {
        negotiation,
        version: 1,
    };
    let (first, second) = (game.negotiations()[0].id(), game.negotiations()[1].id());
    game.handle(owner, accept(first), T0).unwrap();
    // The first deal takes the street, so the second offer has nothing left to buy.
    let events = game.advance(LogicalTime(20_000));
    let reason = CloseReason::ConditionsChanged;
    assert!(events.contains(&GameEvent::NegotiationClosed {
        negotiation: second,
        reason
    }));
    assert!(game.negotiations().is_empty());
}

#[test]
fn a_rival_offer_survives_when_the_opening_buyer_loses_what_was_promised() {
    let (mut game, owner, property) = match_with_owner();
    let [buyer, rival, _] = others(owner);
    play_until(&mut game, |game| !owned_by(game, buyer).is_empty());
    let promised = owned_by(&game, buyer)[0];
    let run = |game: &mut sa_gameplay::Game, actor, command, at| {
        game.handle(actor, command, LogicalTime(at)).unwrap();
    };
    let mut swap = cash_offer(0, property);
    swap.gives.properties.insert(promised);
    run(
        &mut game,
        buyer,
        GameCommand::PublishOffer { owner, terms: swap },
        0,
    );
    let deal = game.negotiations()[0].id();
    let accept = |negotiation| GameCommand::AcceptOffer {
        negotiation,
        version: 1,
    };
    run(&mut game, owner, accept(deal), 0);
    let intervene = GameCommand::Intervene {
        negotiation: deal,
        terms: cash_offer(1_000, property),
    };
    run(&mut game, rival, intervene, 0);
    game.advance(LogicalTime(20_000));

    // While the owner thinks, the promised street is sold in another deal.
    let publish = GameCommand::PublishOffer {
        owner: buyer,
        terms: cash_offer(1_000, promised),
    };
    run(&mut game, rival, publish, 20_000);
    let side_deal = game.negotiations()[1].id();
    run(&mut game, buyer, accept(side_deal), 20_000);
    let events = game.advance(LogicalTime(40_000));
    assert!(events.contains(&GameEvent::OfferExpired {
        negotiation: deal,
        offer: OfferId(0),
        buyer
    }));

    let choice = GameCommand::ChooseOffer {
        negotiation: deal,
        offer: OfferId(1),
        version: 1,
    };
    run(&mut game, owner, choice, 21_000);
    assert_eq!(owner_of(&game, property), Some(rival));
    game.check_invariants().unwrap();
}

#[test]
fn rolling_waits_for_the_window() {
    let (mut game, owner, property) = match_with_owner();
    play_until(&mut game, |game| game.phase() == Phase::AwaitingRoll);
    let buyer = others(owner)[0];
    let publish = GameCommand::PublishOffer {
        owner,
        terms: cash_offer(1_000, property),
    };
    game.handle(buyer, publish, T0).unwrap();
    game.handle(
        owner,
        GameCommand::AcceptOffer {
            negotiation: DEAL,
            version: 1,
        },
        T0,
    )
    .unwrap();
    let refused = game.handle(game.turn(), GameCommand::RollDice, LogicalTime(5_000));
    assert_eq!(refused, Err(RuleError::WindowOpen.into()));
    game.advance(LogicalTime(20_000));
    assert!(
        game.handle(game.turn(), GameCommand::RollDice, LogicalTime(20_000))
            .is_ok()
    );
}

#[test]
fn nobody_can_probe_the_balance_of_another_player() {
    let (mut game, owner, property) = match_with_owner();
    let buyer = others(owner)[0];
    // Asking the owner for an absurd amount of change is accepted as a proposal...
    let mut probe = cash_offer(0, property);
    probe.receives.cash = money(900_000_000);
    game.handle(
        buyer,
        GameCommand::PublishOffer {
            owner,
            terms: probe,
        },
        T0,
    )
    .unwrap();
    // ...and only the owner learns that the owner cannot afford it.
    let accept = GameCommand::AcceptOffer {
        negotiation: DEAL,
        version: 1,
    };
    assert_eq!(
        game.handle(owner, accept, T0),
        Err(GameError::Money(MoneyError::Insufficient))
    );
    // Offering more than your own cash is refused privately.
    let too_much = GameCommand::PublishOffer {
        owner,
        terms: cash_offer(900_000_000, property),
    };
    assert_eq!(
        game.handle(buyer, too_much, T0),
        Err(GameError::Money(MoneyError::Insufficient))
    );
}

/// A two-player match stopped at a debt that the other player could cover.
fn indebted_match() -> (sa_gameplay::Game, sa_gameplay::Debt, PropertyId) {
    let find = |seed| {
        let mut game = new_game(2, seed);
        let in_debt =
            |game: &sa_gameplay::Game| matches!(game.phase(), Phase::AwaitingPayment { .. });
        if !try_play_until(&mut game, in_debt) {
            return None;
        }
        let Phase::AwaitingPayment { debt } = game.phase() else {
            return None;
        };
        let street = *owned_by(&game, game.turn()).first()?;
        (game.balance(PlayerId(1 - game.turn().0)) >= debt.amount).then_some((game, debt, street))
    };
    (0..500).find_map(find).expect("some seed leads to a debt")
}

#[test]
fn t09_an_unpaid_obligation_can_be_rescued_or_ends_in_bankruptcy() {
    let (mut game, debt, street) = indebted_match();
    let debtor = game.turn();
    let friend = PlayerId(1 - debtor.0);
    let refused = game.handle(debtor, GameCommand::PayDebt, T0);
    assert_eq!(refused, Err(GameError::Money(MoneyError::Insufficient)));

    // Failure: titles return to the bank and the friend wins.
    let mut failure = game.clone();
    failure
        .handle(debtor, GameCommand::DeclareBankruptcy, T0)
        .unwrap();
    assert!(owned_by(&failure, debtor).is_empty());
    assert_eq!(failure.phase(), Phase::Finished { winner: friend });
    failure.check_invariants().unwrap();

    // Rescue: the friend buys a street for exactly what is missing.
    let missing = debt.amount.checked_sub(game.balance(debtor)).unwrap();
    let mut terms = cash_offer(0, street);
    terms.gives.cash = missing;
    game.handle(
        friend,
        GameCommand::PublishOffer {
            owner: debtor,
            terms,
        },
        T0,
    )
    .unwrap();
    game.handle(
        debtor,
        GameCommand::AcceptOffer {
            negotiation: DEAL,
            version: 1,
        },
        T0,
    )
    .unwrap();
    game.advance(LogicalTime(20_000));
    let surrender = game.handle(debtor, GameCommand::DeclareBankruptcy, LogicalTime(20_000));
    assert_eq!(surrender, Err(RuleError::CanStillPay.into()));
    game.handle(debtor, GameCommand::PayDebt, LogicalTime(20_000))
        .unwrap();
    assert!(game.is_active(debtor));
    game.check_invariants().unwrap();
}

#[test]
fn t12_a_view_contains_no_private_data_of_others() {
    // An amount that no price of the board could be mistaken for.
    let mut odd = Content::clone(&content());
    odd.rules.starting_cash = Money::from_cents(123_456_789).unwrap();
    let seats: Vec<PlayerId> = (0..4).map(PlayerId).collect();
    let mut game = Game::new(Arc::new(odd), Goals::default(), &seats, 11).unwrap();
    play_until(&mut game, |game| {
        (0..4).any(|id| !owned_by(game, PlayerId(id)).is_empty())
    });
    let secrets: Vec<_> = (0..4)
        .map(PlayerId)
        .flat_map(|id| [game.balance(id), game.net_worth(id)])
        .map(|amount| amount.cents().to_string())
        .collect();
    for me in 0..4u8 {
        let view = game.view_for(PlayerId(me), T0);
        let mut json = serde_json::to_value(view).unwrap();
        let fields = json.as_object_mut().unwrap();
        assert!(fields.remove("my_cash").is_some() && fields.remove("my_net_worth").is_some());
        // Without one's own two fields, no balance or net worth is left, not even one's own.
        let rest = json.to_string();
        assert_eq!(rest.matches("cash").count(), 0);
        for secret in &secrets {
            assert!(
                !rest.contains(secret.as_str()),
                "seat {me} can read {secret}"
            );
        }
    }
}
