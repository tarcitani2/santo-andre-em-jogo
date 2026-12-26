//! The Christmas train: when it comes, what it leaves and who gets it.

use std::collections::BTreeSet;

use super::*;
use crate::{Building, Gift, OpenedGift, TableChange, WorksKind};

fn with_train(seed: u64) -> Game {
    let content = Arc::new(Content::embedded().unwrap().with_train());
    Game::new(content, Goals::default(), &[ANA, BIA, CAIO], seed).unwrap()
}

impl Game {
    fn open(&mut self, gift: Gift) -> (OpenedGift, Vec<GameEvent>) {
        let events = self.arrange(&TableChange::Gift { gift }).unwrap();
        self.check_invariants().unwrap();
        let opened = events.iter().find_map(|event| match event {
            GameEvent::GiftOpened { gift, .. } => Some(*gift),
            _ => None,
        });
        (opened.unwrap(), events)
    }

    fn gifts(&self) -> Vec<usize> {
        self.view_for(ANA, T0)
            .gift_train
            .map_or(Vec::new(), |it| it.gifts)
    }
}

/// Round and turn in which it came and left.
fn trip(seed: u64) -> ((u32, PlayerId), (u32, PlayerId)) {
    let mut game = with_train(seed);
    let (mut came, mut left) = (Vec::new(), Vec::new());
    for _ in 0..60 {
        game.phase = Phase::AwaitingEndTurn;
        for event in game.run(game.turn, GameCommand::EndTurn).unwrap() {
            match event {
                GameEvent::GiftTrainArrived { .. } => came.push((game.round, game.turn)),
                GameEvent::GiftTrainLeft { .. } => left.push((game.round, game.turn)),
                _ => {}
            }
        }
    }
    assert_eq!((came.len(), left.len()), (1, 1), "once in each match");
    (came[0], left[0])
}

#[test]
fn it_comes_once_between_the_fourth_and_the_eighth_round_and_stays_for_three() {
    let trips: Vec<_> = (0..60).map(trip).collect();
    for (came, left) in &trips {
        assert_eq!((came.0 + 3, came.1), *left);
    }
    let rounds: BTreeSet<u32> = trips.iter().map(|(came, _)| came.0).collect();
    assert!(rounds.into_iter().eq(4..=8));
    let turns: BTreeSet<PlayerId> = trips.iter().map(|(came, _)| came.1).collect();
    assert_eq!(
        turns.len(),
        3,
        "not always the same person finds them first"
    );
}

#[test]
fn it_never_comes_out_of_its_season() {
    let mut game = table();
    for _ in 0..12 {
        let events = game.full_round();
        let is_train = |it: &GameEvent| matches!(it, GameEvent::GiftTrainArrived { .. });
        assert!(!events.iter().any(is_train));
    }
    assert_eq!(game.view_for(ANA, T0).gift_train, None);
}

#[test]
fn whoever_goes_over_a_present_takes_one_for_each_turn() {
    let mut game = with_train(3);
    game.arrange(&TableChange::Train { arrives: true }).unwrap();
    let gifts = game.gifts();
    assert_eq!(gifts.len(), 6, "two for each of the three");
    let golden = game.view_for(ANA, T0).gift_train.unwrap().golden.unwrap();
    assert!(gifts.contains(&golden));

    // The golden one comes first, even when it is not the first on the way.
    let mut events = Vec::new();
    let path: Vec<usize> = gifts.clone();
    game.pick_gift(ANA, &path, &mut events).unwrap();
    assert!(matches!(
        events[..],
        [GameEvent::GiftOpened { player: ANA, space, golden: true, .. }] if space == golden
    ));
    game.pick_gift(ANA, &path, &mut events).unwrap();
    assert_eq!((events.len(), game.gifts().len()), (1, 5));
    game.phase = Phase::AwaitingEndTurn;
    game.run(ANA, GameCommand::EndTurn).unwrap();
    let start = game.gifts()[0];
    game.pick_gift(BIA, &[start], &mut events).unwrap();
    assert_eq!(game.gifts().len(), 4);
}

#[test]
fn the_dice_open_what_is_on_the_way() {
    let mut game = with_train(5);
    game.arrange(&TableChange::Train { arrives: true }).unwrap();
    let first = game.gifts()[0];
    game.move_to(ANA, first - 1);
    let events = game.run(ANA, GameCommand::RollDice).unwrap();
    let is_opened = |it: &GameEvent| matches!(it, GameEvent::GiftOpened { player: ANA, .. });
    assert_eq!(events.iter().filter(|it| is_opened(it)).count(), 1);
}

#[test]
fn whoever_got_nothing_is_consoled_when_it_leaves() {
    let mut game = with_train(3);
    game.arrange(&TableChange::Train { arrives: true }).unwrap();
    game.open(Gift::Rents { visits: 2 });
    let before = [ANA, BIA, CAIO].map(|it| game.balance(it));
    let events = game
        .arrange(&TableChange::Train { arrives: false })
        .unwrap();
    let [
        GameEvent::GiftTrainLeft {
            left,
            consoled,
            amount,
        },
    ] = &events[..]
    else {
        panic!("{events:?}")
    };
    assert_eq!((left.len(), &consoled[..]), (6, &[BIA, CAIO][..]));
    assert_eq!(game.balance(ANA), before[0]);
    assert_eq!(game.balance(BIA), before[1].checked_add(*amount).unwrap());
    assert!(game.gifts().is_empty());
}

#[test]
fn money_and_coal() {
    let mut game = with_train(1);
    let amount = money(60_000);
    let before = game.balance(ANA);
    game.open(Gift::Cash { amount });
    assert_eq!(game.balance(ANA), before.checked_add(amount).unwrap());
    game.open(Gift::Coal { amount });
    assert_eq!(game.balance(ANA), before);
    game.set_cash(ANA, 10);
    game.open(Gift::Coal { amount });
    assert!(matches!(game.phase, Phase::AwaitingPayment { .. }));
}

#[test]
fn free_works_go_on_top_of_what_is_there() {
    let mut game = with_train(1);
    let otherwise = money(90_000);
    let gift = Gift::Works { otherwise };
    assert_eq!(game.open(gift).0, OpenedGift::Cash { amount: otherwise });
    let [bare, built] = [street(0, 0), street(3, 0)];
    game.give(ANA, &[bare]);
    let (kind, level) = (WorksKind::Residential, 1);
    let first = OpenedGift::Works {
        property: bare,
        kind,
        level,
    };
    assert_eq!(game.open(gift).0, first);
    game.give(ANA, &[built]);
    let kind = WorksKind::Commercial;
    game.titles[bare.index()].building = None;
    game.titles[built.index()].building = Some(Building { kind, level: 2 });
    let top = OpenedGift::Works {
        property: built,
        kind,
        level: 3,
    };
    assert_eq!(game.open(gift).0, top);
}

#[test]
fn the_bank_pays_the_next_rents_and_the_owner_gets_them() {
    let mut game = with_train(1);
    let theirs = street(3, 0);
    game.give(BIA, &[theirs]);
    game.open(Gift::Rents { visits: 2 });
    assert!(game.view_for(BIA, T0).players[0].next_rent_free);
    let rent = game.rent(theirs);
    let (ana, bia) = (game.balance(ANA), game.balance(BIA));
    let events = game.visit(theirs);
    let covered = GameEvent::RentCovered {
        player: ANA,
        property: theirs,
        amount: rent,
    };
    assert!(events.contains(&covered), "{events:?}");
    assert_eq!(game.balance(ANA), ana);
    assert_eq!(game.balance(BIA), bia.checked_add(rent).unwrap());
    game.visit(theirs);
    game.visit(theirs);
    assert_eq!(game.balance(ANA), ana.checked_sub(rent).unwrap());
}

#[test]
fn a_card_goes_to_the_hand_in_secret_unless_it_is_full() {
    let mut game = with_train(1);
    let otherwise = money(60_000);
    for size in 1..=3 {
        assert_eq!(game.open(Gift::Card { otherwise }).0, OpenedGift::Card);
        assert_eq!(game.player(ANA).unwrap().hand.len(), size);
    }
    let full = game.open(Gift::Card { otherwise }).0;
    assert_eq!(full, OpenedGift::Cash { amount: otherwise });
}

#[test]
fn the_golden_one_is_a_cheap_free_street() {
    let mut game = with_train(1);
    let (OpenedGift::Street { property }, _) = game.open(Gift::Golden) else {
        panic!("there were free streets")
    };
    assert_eq!(game.owner_of(property), Some(ANA));
    let streets: Vec<PropertyId> = game
        .property_ids()
        .filter(|&id| game.check_street(id).is_ok())
        .collect();
    let cheaper = streets
        .iter()
        .filter(|&&id| game.quote(id) < game.quote(property));
    assert!(cheaper.count() < streets.len() / 2);
    game.give(BIA, &streets);
    let amount = game.content.gift_train.golden.otherwise;
    assert_eq!(game.open(Gift::Golden).0, OpenedGift::Cash { amount });
}
