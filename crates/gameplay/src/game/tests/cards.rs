use super::*;
use crate::{Building, Debt, ReleaseReason, RuleError, WorksKind};

const DEADLINE: LogicalTime = LogicalTime(10_000);

const fn play(card: CardId, target_property: Option<PropertyId>) -> GameCommand {
    GameCommand::PlayCard {
        card,
        target_property,
        target_player: None,
    }
}

fn position(game: &Game, player: PlayerId) -> usize {
    game.player(player).unwrap().position
}

/// Bia owns a street with two levels. Ana, in turn, holds the card.
fn target_with(code: &str) -> (Game, PropertyId, CardId) {
    let mut game = table();
    let street = street(2, 0);
    game.give(BIA, &[street]);
    let kind = WorksKind::Commercial;
    game.titles[street.index()].building = Some(Building { kind, level: 2 });
    let card = game.deal(ANA, code);
    (game, street, card)
}

#[test]
fn money_cards_pay_and_charge_the_bank_and_the_others() {
    let start = table().balance(ANA).cents();
    let after = |code: &str| {
        let mut game = table();
        let events = game.draw(code);
        assert!(events.contains(&GameEvent::CardDrawn {
            player: ANA,
            code: Some(code.into())
        }));
        let amount = events.iter().find_map(|event| match event {
            GameEvent::CardEffect { amount, .. } => *amount,
            _ => None,
        });
        assert_eq!(game.phase, Phase::AwaitingEndTurn);
        let bia = game.balance(BIA).cents() - start;
        assert_eq!(game.balance(CAIO).cents() - start, bia);
        (
            game.balance(ANA).cents() - start,
            bia,
            amount.unwrap().cents(),
        )
    };
    for code in ["troco_da_feira", "cpf_na_nota"] {
        let (ana, others, amount) = after(code);
        assert!(ana == amount && others == 0 && amount > 0, "{code}");
    }
    for code in ["conta_de_luz", "multa_de_transito"] {
        let (ana, others, amount) = after(code);
        assert!(ana == -amount && others == 0 && amount > 0, "{code}");
    }
    let (ana, others, amount) = after("rateio_do_churrasco");
    assert!(ana == -amount && others * 2 == amount && amount > 0);
    let (ana, others, amount) = after("vaquinha_de_aniversario");
    assert!(ana == amount && others * 2 == -amount && amount > 0);
    assert_eq!(
        after("reforma_geral"),
        (0, 0, 0),
        "no works, nothing to repair"
    );
}

#[test]
fn repairs_cost_more_for_who_built_more() {
    let mut game = table();
    let street = street(0, 0);
    game.give(ANA, &[street]);
    let kind = WorksKind::Residential;
    game.titles[street.index()].building = Some(Building { kind, level: 3 });
    let before = game.balance(ANA);
    game.draw("reforma_geral");
    assert_eq!(
        game.balance(ANA),
        before.checked_sub(money(120_000)).unwrap()
    );
}

#[test]
fn travel_cards_move_and_apply_the_new_space() {
    let mut game = table();
    let rail = game.company(Sector::Rail);
    game.give(BIA, &[rail]);
    let (ana, bia) = (game.balance(ANA), game.balance(BIA));
    let events = game.draw("trem_expresso");
    let station = game.content.board.properties()[rail.index()].space;
    assert!(events.contains(&GameEvent::PlayerMoved {
        player: ANA,
        from: 4,
        to: station
    }));
    let fare = game.rent(rail).times(7).unwrap();
    assert_eq!(game.balance(BIA), bia.checked_add(fare).unwrap());
    assert_eq!(
        game.balance(ANA),
        ana.checked_sub(fare).unwrap(),
        "the start was not on the way"
    );

    let mut game = table();
    let salary = game.content.rules.salary;
    game.draw("volta_ao_inicio");
    assert_eq!(position(&game, ANA), 0);
    assert_eq!(game.balance(ANA), ana.checked_add(salary).unwrap());

    let mut game = table();
    game.draw("atalho");
    assert_eq!(position(&game, ANA), 7);
    assert!(matches!(game.phase, Phase::AwaitingPurchase { .. }));

    let mut game = table();
    game.draw("contramao");
    assert_eq!(position(&game, ANA), 1);
    assert_eq!(game.balance(ANA), ana, "going back pays no salary");

    let mut game = table();
    game.draw("flagrante");
    assert_eq!(game.player(ANA).unwrap().jailed, Some(3));
}

#[test]
fn whoever_cannot_chip_in_owes_it_until_the_own_turn() {
    let mut game = table();
    game.set_cash(BIA, 0);
    let events = game.draw("vaquinha_de_aniversario");
    let amount = money(25_000);
    let pending = GameEvent::ObligationPending {
        player: BIA,
        creditor: Some(ANA),
        amount,
    };
    assert!(events.contains(&pending));
    assert_eq!(game.net_worth(BIA), Money::ZERO);
    assert_eq!(
        game.phase,
        Phase::AwaitingEndTurn,
        "Ana does not wait for Bia"
    );
    game.run(ANA, GameCommand::EndTurn).unwrap();
    assert_eq!(
        game.phase,
        Phase::AwaitingPayment {
            debt: Debt::to(Some(ANA), amount)
        }
    );
    let before = game.balance(ANA);
    game.set_cash(BIA, 25_000);
    game.run(BIA, GameCommand::PayDebt).unwrap();
    assert_eq!(game.phase, Phase::AwaitingRoll);
    assert_eq!(game.balance(ANA), before.checked_add(amount).unwrap());
}

#[test]
fn a_split_bill_stops_at_the_first_friend_that_cannot_be_paid() {
    let mut game = table();
    game.set_cash(ANA, 30_000);
    game.draw("rateio_do_churrasco");
    let debt = Debt::to(Some(CAIO), money(20_000));
    assert_eq!(game.phase, Phase::AwaitingPayment { debt });
    assert_eq!(game.balance(ANA), money(10_000), "Bia was paid");
}

#[test]
fn t12_strategic_cards_stay_secret() {
    let mut game = table();
    let events = game.draw("propaganda");
    assert_eq!(
        events,
        [GameEvent::CardDrawn {
            player: ANA,
            code: None
        }]
    );
    let mine = game.view_for(ANA, T0);
    assert_eq!(mine.my_cards[0].code, "propaganda");
    let theirs = game.view_for(BIA, T0);
    assert_eq!((theirs.players[0].cards, theirs.my_cards.len()), (1, 0));
    assert!(
        !serde_json::to_string(&theirs)
            .unwrap()
            .contains("propaganda")
    );
    // Guessing identifiers teaches nothing: the answer is the same for any card.
    let card = mine.my_cards[0].id;
    for guess in [card, CardId(999)] {
        let refused = game.run(BIA, GameCommand::UseDefense { card: guess });
        assert_eq!(refused, Err(RuleError::NoAttack.into()));
    }
}

#[test]
fn one_card_too_many_has_to_go() {
    let mut game = table();
    for code in ["habeas_corpus", "ta_no_papel", "passe_livre"] {
        game.deal(ANA, code);
    }
    game.draw("propaganda");
    assert_eq!(game.phase, Phase::AwaitingDiscard);
    assert_eq!(
        game.run(ANA, GameCommand::EndTurn),
        Err(RuleError::WrongPhase.into())
    );
    let stranger = GameCommand::DiscardCard { card: CardId(999) };
    assert_eq!(game.run(ANA, stranger), Err(RuleError::UnknownCard.into()));
    let first = game.view_for(ANA, T0).my_cards[0].id;
    let command = game.autopilot(false).unwrap();
    assert_eq!(command, GameCommand::DiscardCard { card: first });
    game.run(ANA, command).unwrap();
    assert_eq!(game.phase, Phase::AwaitingEndTurn);
    assert_eq!(game.view_for(ANA, T0).my_cards.len(), 3);
}

#[test]
fn a_sabotage_waits_ten_seconds_and_then_happens() {
    let (mut game, street, card) = target_with("greve_na_porta");
    let events = game.run(ANA, play(card, Some(street))).unwrap();
    let opened = GameEvent::AttackOpened {
        by: ANA,
        code: "greve_na_porta".into(),
        target_property: Some(street),
        target_player: Some(BIA),
    };
    assert_eq!(events, [opened]);
    assert_eq!(
        game.view_for(CAIO, LogicalTime(4_000))
            .attack
            .unwrap()
            .remaining_ms,
        6_000
    );
    assert!(game.rent(street) > Money::ZERO, "nothing happened yet");
    for command in [GameCommand::RollDice, play(card, Some(street))] {
        assert!(game.run(ANA, command).is_err());
    }
    assert_eq!(game.next_deadline(), Some(DEADLINE));
    assert!(game.advance(LogicalTime(9_999)).is_empty());
    let events = game.advance(DEADLINE);
    assert!(matches!(events[..], [GameEvent::AttackLanded { .. }]));
    assert_eq!(game.rent(street), Money::ZERO);
    assert_eq!(
        game.view_for(CAIO, T0).properties[street.index()].effects[0].rounds_left,
        1
    );

    // Caio and Bia had their turns. When it is Ana's again, the strike is over.
    game.turn = CAIO;
    let before = game.balance(CAIO);
    game.visit(street);
    assert_eq!(game.balance(CAIO), before);
    game.run(CAIO, GameCommand::EndTurn).unwrap();
    assert_eq!(game.turn, ANA);
    assert!(game.rent(street) > Money::ZERO);
}

#[test]
fn anyone_can_block_a_sabotage_with_the_right_card() {
    let (mut game, street, card) = target_with("fiscal_na_obra");
    let shield = game.deal(CAIO, "ta_no_papel");
    let wrong = game.deal(CAIO, "habeas_corpus");
    let own_shield = game.deal(ANA, "ta_no_papel");
    let defend = |card| GameCommand::UseDefense { card };
    assert_eq!(
        game.run(CAIO, defend(shield)),
        Err(RuleError::NoAttack.into())
    );
    assert_eq!(
        game.run(ANA, play(own_shield, None)),
        Err(RuleError::OnlyInReaction.into())
    );
    game.run(ANA, play(card, Some(street))).unwrap();
    assert_eq!(
        game.run(CAIO, defend(wrong)),
        Err(RuleError::NotADefense.into())
    );
    assert_eq!(
        game.run(BIA, defend(shield)),
        Err(RuleError::UnknownCard.into())
    );
    assert_eq!(
        game.run(ANA, defend(own_shield)),
        Err(RuleError::NoAttack.into())
    );
    let events = game.run(CAIO, defend(shield)).unwrap();
    assert_eq!(events, [GameEvent::AttackBlocked { by: CAIO }]);
    let bia = game.balance(BIA);
    assert!(game.advance(DEADLINE).is_empty());
    assert_eq!(game.balance(BIA), bia);
    assert_eq!(
        game.view_for(CAIO, T0).my_cards.len(),
        1,
        "the defence was spent"
    );
}

#[test]
fn the_inspector_charges_each_level_even_from_who_has_no_money() {
    let (mut game, street, card) = target_with("fiscal_na_obra");
    let mut broke = game.clone();
    let before = game.balance(BIA);
    game.run(ANA, play(card, Some(street))).unwrap();
    game.advance(DEADLINE);
    let fine = money(100_000);
    assert_eq!(game.balance(BIA), before.checked_sub(fine).unwrap());

    broke.set_cash(BIA, 0);
    broke.run(ANA, play(card, Some(street))).unwrap();
    broke.advance(DEADLINE);
    assert_eq!(broke.phase, Phase::AwaitingRoll, "it is still Ana's turn");
    broke.phase = Phase::AwaitingEndTurn;
    broke.run(ANA, GameCommand::EndTurn).unwrap();
    assert_eq!(
        broke.phase,
        Phase::AwaitingPayment {
            debt: Debt::to(None, fine)
        }
    );
}

#[test]
fn sabotage_needs_a_valid_target() {
    let (mut game, bias, card) = target_with("fiscal_na_obra");
    let (mine, empty, free) = (street(0, 0), street(0, 1), street(0, 2));
    game.give(ANA, &[mine]);
    game.give(BIA, &[empty]);
    let rail = game.company(Sector::Rail);
    for target in [None, Some(mine), Some(empty), Some(free)] {
        let refused = game.run(ANA, play(card, target));
        assert_eq!(refused, Err(RuleError::InvalidTarget.into()), "{target:?}");
    }
    assert_eq!(
        game.run(ANA, play(card, Some(rail))),
        Err(RuleError::NotAStreet.into())
    );
    assert_eq!(
        game.run(BIA, play(card, Some(bias))),
        Err(RuleError::NotYourTurn.into())
    );
}

#[test]
fn a_halted_work_lasts_through_the_next_turn_of_the_owner() {
    let (mut game, street, card) = target_with("obra_parada");
    game.run(ANA, play(card, Some(street))).unwrap();
    game.advance(DEADLINE);
    game.phase = Phase::AwaitingEndTurn;
    game.run(ANA, GameCommand::EndTurn).unwrap();
    let build = GameCommand::Build {
        property: street,
        kind: WorksKind::Commercial,
    };
    assert_eq!(
        game.run(BIA, build.clone()),
        Err(RuleError::WorksHalted.into())
    );
    game.full_round();
    game.run(BIA, build).unwrap();
}

#[test]
fn gossip_lowers_the_quote_and_playing_it_again_only_renews() {
    let (mut game, street, card) = target_with("fofoca_no_bairro");
    let quote = game.quote(street);
    let sabotage = |game: &mut Game, card| {
        game.run(ANA, play(card, Some(street))).unwrap();
        game.advance(DEADLINE);
    };
    sabotage(&mut game, card);
    let lowered = game.quote(street);
    assert!(lowered < quote);
    let second = game.deal(ANA, "fofoca_no_bairro");
    sabotage(&mut game, second);
    assert_eq!(game.quote(street), lowered);
    for _ in 0..2 {
        assert!(!game.titles[street.index()].marks.is_empty());
        game.full_round();
    }
    assert!(game.titles[street.index()].marks.is_empty());
}

#[test]
fn an_effect_ends_even_if_who_caused_it_left() {
    let (mut game, street, card) = target_with("greve_na_porta");
    game.run(ANA, play(card, Some(street))).unwrap();
    game.advance(DEADLINE);
    game.set_cash(ANA, 0);
    game.land(39);
    game.run(ANA, GameCommand::DeclareBankruptcy).unwrap();
    game.full_round();
    assert!(game.titles[street.index()].marks.is_empty());
}

#[test]
fn advantages_help_whoever_plays_them() {
    let mut game = table();
    let (mine, bias) = (street(0, 0), street(7, 0));
    game.give(ANA, &[mine]);
    game.give(BIA, &[bias]);
    let rent = game.rent(mine);
    let card = game.deal(ANA, "propaganda");
    assert_eq!(
        game.run(ANA, play(card, Some(bias))),
        Err(RuleError::NotYourProperty.into())
    );
    game.run(ANA, play(card, Some(mine))).unwrap();
    assert_eq!(
        game.rent(mine),
        rent.scale(sa_domain::BasisPoints(15_000)).unwrap()
    );

    let card = game.deal(ANA, "passe_livre");
    game.run(ANA, play(card, None)).unwrap();
    assert!(game.view_for(BIA, T0).players[0].next_rent_free);
    let before = game.balance(ANA);
    let events = game.visit(bias);
    assert_eq!(
        events,
        [GameEvent::RentWaived {
            player: ANA,
            property: bias
        }]
    );
    assert_eq!(game.balance(ANA), before);
    game.visit(bias);
    assert!(game.balance(ANA) < before, "only the next one was free");
}

#[test]
fn habeas_corpus_frees_from_prison() {
    let mut game = table();
    let card = game.deal(ANA, "habeas_corpus");
    assert_eq!(
        game.run(ANA, play(card, None)),
        Err(RuleError::NotJailed.into())
    );
    game.draw("flagrante");
    game.full_round();
    let events = game.run(ANA, play(card, None)).unwrap();
    let released = GameEvent::ReleasedFromJail {
        player: ANA,
        paid_by: None,
        reason: ReleaseReason::Card,
    };
    assert_eq!(events[0], released);
    assert_eq!(game.phase, Phase::AwaitingRoll);
}

#[test]
fn an_attack_dies_with_the_target_or_the_attacker() {
    let (mut game, street, card) = target_with("fofoca_no_bairro");
    game.run(ANA, play(card, Some(street))).unwrap();
    let mut without_target = game.clone();
    without_target.set_owner(street, None);
    assert!(without_target.advance(DEADLINE).is_empty());
    game.clear_estate(ANA);
    assert!(game.attack.is_none());
}
