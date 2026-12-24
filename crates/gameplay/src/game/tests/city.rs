use super::*;
use crate::{Building, Weather, WorksKind};

impl Game {
    /// The player in turn lands on a city event with a known one on top of the deck.
    fn happen(&mut self, code: &str) -> Vec<GameEvent> {
        let index = self.content.events.iter().position(|it| it.code == code);
        self.event_deck.put_on_top(index.unwrap());
        let spaces = &self.content.board.spaces;
        let event = |space: &Space| matches!(space, Space::CityEvent { .. });
        self.land(spaces.iter().position(event).unwrap())
    }

    fn raise(&mut self, owner: PlayerId, property: PropertyId, kind: WorksKind, level: u8) {
        self.give(owner, &[property]);
        self.titles[property.index()].building = Some(Building { kind, level });
    }
}

/// Rents of a street with two levels of each kind, in the order of [`WorksKind::ALL`].
fn rents(game: &Game, property: PropertyId) -> Vec<Money> {
    let with = |kind| game.rent_with(property, Some(Building { kind, level: 2 }));
    WorksKind::ALL.into_iter().map(with).collect()
}

/// Share of each rent that is left, in percent.
fn left(before: &[Money], after: &[Money]) -> Vec<i64> {
    let share = |(old, new): (&Money, &Money)| new.cents() * 100 / old.cents();
    before.iter().zip(after).map(share).collect()
}

#[test]
fn t08_a_flood_acts_once_and_ends_by_itself() {
    let mut game = table();
    let before: Vec<Money> = game.property_ids().map(|id| game.quote(id)).collect();
    let events = game.happen("enchente");
    let [
        GameEvent::CityEvent {
            code,
            neighborhood: Some(place),
            weather,
        },
    ] = &events[..]
    else {
        panic!("{events:?}")
    };
    assert_eq!((code.as_str(), *weather), ("enchente", Weather::Storm));
    let board = game.content.board.clone();
    let flooded = board.neighborhoods.iter().position(|it| &it.id == place);
    let lowered = |game: &Game| -> Vec<PropertyId> {
        let ids = game.property_ids();
        ids.filter(|id| game.quote(*id) < before[id.index()])
            .collect()
    };
    assert_eq!(lowered(&game), board.streets_of(flooded.unwrap()));
    let street = board.streets_of(flooded.unwrap())[0];
    let wet = game.quote(street);
    let expected = before[street.index()]
        .scale(sa_domain::BasisPoints(8_500))
        .unwrap();
    assert_eq!(wet, expected);

    // Looking again, playing on and the time of the day do not apply it twice.
    let city = game.view_for(BIA, T0).city;
    assert_eq!(
        (city.weather, city.events[0].rounds_left),
        (Weather::Storm, 2)
    );
    assert!(game.advance(LogicalTime(3_600_000)).is_empty());
    assert_eq!(game.quote(street), wet);

    let events = game.full_round();
    assert!(
        !events
            .iter()
            .any(|it| matches!(it, GameEvent::CityEventEnded { .. }))
    );
    let events = game.full_round();
    let ended = GameEvent::CityEventEnded {
        code: "enchente".into(),
    };
    assert_eq!(events.iter().filter(|it| **it == ended).count(), 1);
    assert!(lowered(&game).is_empty());
    assert_eq!(game.view_for(BIA, T0).city.weather, Weather::Clear);
}

#[test]
fn each_kind_of_building_has_its_own_risk() {
    let start = table();
    let anywhere = street(6, 0);
    let calm = rents(&start, anywhere);
    let after = |code: &str| {
        let mut game = start.clone();
        game.happen(code);
        left(&calm, &rents(&game, anywhere))
    };
    let blackout = after("apagao");
    assert!(blackout[0] >= 90 && blackout[1] <= 60 && blackout[2] == 100 && blackout[3] <= 60);
    let strike = after("greve_dos_trens");
    assert!(strike[0] == 100 && strike[1] < 100 && strike[2] == 100 && strike[3] < 100);
    let crisis = after("crise_industrial");
    assert!(
        crisis[2] < 50 && crisis[0] > 90 && crisis[3] > 90,
        "{crisis:?}"
    );
}

#[test]
fn closed_companies_charge_nothing() {
    for (code, sector) in [("greve_dos_trens", Sector::Rail), ("apagao", Sector::Mall)] {
        let mut game = table();
        let company = game.company(sector);
        game.give(BIA, &[company]);
        game.happen(code);
        let before = game.balance(ANA);
        game.visit(company);
        assert_eq!(game.balance(ANA), before);
        game.full_round();
        assert!(game.rent(company) > Money::ZERO);
    }
}

#[test]
fn the_festival_is_only_in_its_neighborhood() {
    let mut game = table();
    let (there, here) = (street(0, 0), street(1, 0));
    let (rent, other) = (game.rent(there), game.rent(here));
    game.happen("festival_de_inverno");
    assert_eq!(
        game.rent(there),
        rent.scale(sa_domain::BasisPoints(15_000)).unwrap()
    );
    assert_eq!(game.rent(here), other);
}

#[test]
fn a_new_corridor_is_forever_and_adds_up() {
    let mut game = table();
    let total = |game: &Game| -> i64 { game.property_ids().map(|id| game.quote(id).cents()).sum() };
    let start = total(&game);
    game.happen("corredor_novo");
    let once = total(&game);
    assert!(once > start);
    assert!(
        game.view_for(ANA, T0).city.events.is_empty(),
        "there is nothing to count down"
    );
    game.happen("corredor_novo");
    assert!(total(&game) > once);
    for _ in 0..5 {
        let events = game.full_round();
        assert!(
            !events
                .iter()
                .any(|it| matches!(it, GameEvent::CityEventEnded { .. }))
        );
    }
}

#[test]
fn interest_rises_and_falls_for_new_loans_only() {
    let mut game = table();
    let borrow = GameCommand::Borrow {
        amount: money(100_000),
        installments: 2,
    };
    game.run(ANA, borrow).unwrap();
    let (rate, signed) = (game.interest(), game.loans.clone());
    game.happen("alta_dos_juros");
    assert_eq!(game.interest().0, rate.0 + 100);
    assert_eq!(game.view_for(BIA, T0).interest_bps, game.interest());
    assert_eq!(game.credit(BIA).rate_bps, game.interest());
    assert_eq!(game.loans, signed);
    for _ in 0..9 {
        game.happen("queda_dos_juros");
    }
    assert_eq!(game.interest().0, 0, "never negative");
}

#[test]
fn the_tax_inspection_finds_whoever_built_the_most() {
    let mut game = table();
    game.happen("operacao_fiscal");
    let start = game.balance(ANA);
    assert!(
        [BIA, CAIO].iter().all(|&id| game.balance(id) == start),
        "nobody built anything"
    );

    game.raise(ANA, street(0, 0), WorksKind::Residential, 1);
    game.raise(BIA, street(1, 0), WorksKind::Residential, 2);
    game.raise(CAIO, street(2, 0), WorksKind::Residential, 2);
    game.happen("operacao_fiscal");
    let fined = start.checked_sub(money(60_000)).unwrap();
    assert_eq!(game.balance(ANA), start);
    assert_eq!(
        (game.balance(BIA), game.balance(CAIO)),
        (fined, fined),
        "a tie fines both"
    );
}

#[test]
fn the_same_passing_event_starts_over_instead_of_adding_up() {
    let mut game = table();
    let street = street(4, 0);
    game.happen("feirao_da_casa_propria");
    let once = game.quote(street);
    game.full_round();
    let inflation = game.quote(street).checked_sub(once).unwrap();
    game.happen("feirao_da_casa_propria");
    assert_eq!(game.quote(street), once.checked_add(inflation).unwrap());
    assert_eq!(game.view_for(ANA, T0).city.events.len(), 1);
    assert_eq!(game.view_for(ANA, T0).city.events[0].rounds_left, 2);
}
