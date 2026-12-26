//! Nobody holds the table with proposals, and whoever offers has to stand by it.

use sa_contracts::{ContractError, Terms};
use sa_domain::NegotiationId;

use super::*;
use crate::RuleError;

fn wanting(property: PropertyId, reais: i64) -> Terms {
    let mut terms = Terms::default();
    terms.gives.cash = money(reais);
    terms.receives.properties.insert(property);
    terms
}

fn offer(owner: PlayerId, property: PropertyId, reais: i64) -> GameCommand {
    GameCommand::PublishOffer {
        owner,
        terms: wanting(property, reais),
    }
}

fn last_deal(game: &Game) -> NegotiationId {
    game.negotiations.last().unwrap().id()
}

impl Game {
    fn close(&mut self, actor: PlayerId) -> Result<Vec<GameEvent>, GameError> {
        let negotiation = last_deal(self);
        self.run(actor, GameCommand::CloseOffer { negotiation })
    }

    fn accept(&mut self, actor: PlayerId) -> Result<Vec<GameEvent>, GameError> {
        let negotiation = last_deal(self);
        let version = 1;
        let accept = GameCommand::AcceptOffer {
            negotiation,
            version,
        };
        self.run(actor, accept)
    }
}

#[test]
fn an_offer_stands_for_a_whole_lap_but_may_be_refused_at_once() {
    let mut game = table();
    let [first, second] = [street(0, 0), street(0, 1)];
    game.give(BIA, &[first, second]);
    game.run(ANA, offer(BIA, first, 900_000)).unwrap();
    let view = game.view_for(ANA, T0);
    assert!(view.negotiations[0].firm);
    assert_eq!(game.close(ANA), Err(RuleError::MustHonor.into()));
    game.full_round();
    assert!(!game.view_for(ANA, T0).negotiations[0].firm);
    game.close(ANA).unwrap();

    game.run(ANA, offer(BIA, second, 1)).unwrap();
    game.close(BIA).unwrap();
    assert!(game.negotiations.is_empty());
}

#[test]
fn whoever_was_refused_waits_for_the_own_turn_to_insist() {
    let mut game = table();
    let [mine, other] = [street(0, 0), street(0, 1)];
    game.give(BIA, &[mine, other]);
    game.run(ANA, offer(BIA, mine, 1)).unwrap();
    game.close(BIA).unwrap();
    let again = game.run(ANA, offer(BIA, mine, 500_000));
    assert_eq!(again, Err(RuleError::JustRefused.into()));
    // Another street is another conversation, and other people may ask for the same one.
    game.run(ANA, offer(BIA, other, 1)).unwrap();
    game.run(CAIO, offer(BIA, mine, 1)).unwrap();
    game.full_round();
    game.run(ANA, offer(BIA, mine, 500_000)).unwrap();
}

#[test]
fn proposals_of_every_kind_share_one_allowance_for_each_turn() {
    let mut game = table();
    let streets: Vec<PropertyId> = (0..3)
        .flat_map(|it| [street(it, 0), street(it, 1)])
        .collect();
    game.give(BIA, &streets);
    let allowance = usize::from(game.content.rules.talks.per_turn);
    assert_eq!(usize::from(game.view_for(ANA, T0).my_proposals_left), 5);
    for &property in &streets[..allowance] {
        game.run(ANA, offer(BIA, property, 1)).unwrap();
        game.close(BIA).unwrap();
    }
    assert_eq!(game.view_for(ANA, T0).my_proposals_left, 0);
    let more = game.run(ANA, offer(BIA, streets[allowance], 1));
    assert_eq!(more, Err(RuleError::ProposalLimit.into()));
    // Nobody else pays for it, and the next turn renews it.
    game.phase = Phase::AwaitingEndTurn;
    game.run(ANA, GameCommand::EndTurn).unwrap();
    game.run(ANA, offer(BIA, streets[allowance], 1)).unwrap();
}

#[test]
fn a_debtor_cannot_ask_for_installments_for_ever() {
    let mut game = table();
    let theirs = street(3, 0);
    game.give(BIA, &[theirs]);
    game.set_cash(ANA, 0);
    game.visit(theirs);
    assert!(matches!(game.phase, Phase::AwaitingPayment { .. }));
    for round in 0..5 {
        let installments = 2 + round % 2;
        game.run(ANA, GameCommand::ProposeInstallments { installments })
            .unwrap();
        game.run(BIA, GameCommand::AnswerInstallments { accept: false })
            .unwrap();
    }
    let ask = GameCommand::ProposeInstallments { installments: 2 };
    assert_eq!(game.run(ANA, ask), Err(RuleError::ProposalLimit.into()));
}

#[test]
fn counteroffers_and_disputes_have_an_end() {
    let mut game = table();
    let streets = [street(0, 0), street(0, 1), street(0, 2)];
    game.give(BIA, &streets);
    game.run(ANA, offer(BIA, streets[0], 1)).unwrap();
    let negotiation = last_deal(&game);
    let limit = game.content.rules.talks.counters;
    let counter = |version, reais| GameCommand::CounterOffer {
        negotiation,
        version,
        terms: wanting(streets[0], reais),
    };
    for version in 1..=limit {
        let actor = if version % 2 == 1 { BIA } else { ANA };
        game.run(actor, counter(version, 100)).unwrap();
    }
    let more = game.run(BIA, counter(limit + 1, 100));
    assert_eq!(more, Err(RuleError::TooManyCounters.into()));
    game.close(BIA).unwrap();

    // The dice wait for each dispute. The third one waits for the next turn.
    for (index, &property) in streets.iter().enumerate() {
        game.run(CAIO, offer(BIA, property, 1)).unwrap();
        let accepted = game.accept(BIA);
        if index < 2 {
            accepted.unwrap();
            game.advance(LogicalTime(20_000));
        } else {
            assert_eq!(accepted, Err(RuleError::TooManyDisputes.into()));
        }
    }
    let roll = game.run(ANA, GameCommand::RollDice);
    assert!(roll.is_ok(), "{roll:?}");
}

#[test]
fn a_cover_may_only_go_up() {
    let mut game = table();
    let mine = street(0, 0);
    game.give(BIA, &[mine]);
    game.run(ANA, offer(BIA, mine, 1_000)).unwrap();
    game.accept(BIA).unwrap();
    let negotiation = last_deal(&game);
    let cover = |reais| GameCommand::Intervene {
        negotiation,
        terms: wanting(mine, reais),
    };
    game.run(CAIO, cover(900_000)).unwrap();
    let lower = game.run(CAIO, cover(1));
    assert_eq!(lower, Err(ContractError::LowerBid.into()));
    game.run(CAIO, cover(950_000)).unwrap();
}

#[test]
fn a_cover_that_beats_nothing_does_not_buy_time() {
    let mut game = table();
    let [mine, mortgage] = [street(0, 0), street(3, 0)];
    game.give(BIA, &[mine]);
    game.give(CAIO, &[mortgage]);
    game.run(ANA, offer(BIA, mine, 1_000)).unwrap();
    game.accept(BIA).unwrap();
    let negotiation = last_deal(&game);
    let cover = |terms| GameCommand::Intervene { negotiation, terms };
    for reais in [1, 1_000] {
        let result = game.run(CAIO, cover(wanting(mine, reais)));
        assert_eq!(result, Err(ContractError::LowerBid.into()));
    }
    // Less money with a street on top is another matter: only the owner can compare them.
    let mut terms = wanting(mine, 1);
    terms.gives.properties.insert(mortgage);
    game.run(CAIO, cover(terms)).unwrap();
}

#[test]
fn what_was_offered_stays_with_its_owner_unless_there_is_a_debt_to_pay() {
    let mut game = table();
    let [mine, theirs] = [street(0, 0), street(3, 0)];
    game.give(ANA, &[mine]);
    game.give(BIA, &[theirs]);
    let mut terms = Terms::default();
    terms.gives.properties.insert(mine);
    terms.receives.properties.insert(theirs);
    game.run(ANA, GameCommand::PublishOffer { owner: BIA, terms })
        .unwrap();
    let sell = GameCommand::SellProperty { property: mine };
    assert_eq!(
        game.run(ANA, sell.clone()),
        Err(RuleError::MustHonor.into())
    );
    game.set_cash(ANA, 0);
    game.visit(theirs);
    game.run(ANA, sell).unwrap();
}

#[test]
fn a_debt_from_a_deal_stops_the_turn_of_whoever_made_it() {
    let mut game = table();
    let theirs = street(3, 0);
    game.give(BIA, &[theirs]);
    game.run(ANA, offer(BIA, theirs, 800_000)).unwrap();
    game.accept(BIA).unwrap();
    game.set_cash(ANA, 300_000);
    let events = game.advance(LogicalTime(20_000));
    let owed = GameEvent::DealOwed {
        player: ANA,
        creditor: BIA,
        amount: money(500_000),
    };
    assert!(events.contains(&owed), "{events:?}");
    assert_eq!(game.owner_of(theirs), Some(ANA));
    let Phase::AwaitingPayment { debt } = game.phase else {
        panic!("{:?}", game.phase)
    };
    assert_eq!((debt.creditor, debt.amount), (Some(BIA), money(500_000)));
    game.check_invariants().unwrap();
}
