//! The Christmas train in a match: when it comes, where the presents fall and who opens them.

use std::collections::{BTreeMap, BTreeSet};
use std::sync::Arc;

use sa_domain::{GameRng, Money, PlayerId, PropertyId};
use sa_economy::Account;

use super::{Building, Debt, Game, Outcome};
use crate::{
    CardKind, Content, GameError, GameEvent, Gift, GiftTrainView, OpenedGift, RuleError, Space,
    WorksKind,
};

/// The only trip of a match.
#[derive(Clone, Debug, PartialEq, Eq)]
pub(super) struct Trip {
    /// The round and the seat whose turn it opens. Secret until it comes. Always the first seat
    /// would be always the first one to find a present.
    comes_at: (u32, usize),
    /// The spaces with a present, and whether it is the golden one.
    gifts: BTreeMap<usize, bool>,
    /// Whoever already opened something.
    lucky: BTreeSet<PlayerId>,
    stage: Stage,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Stage {
    Waiting,
    Here,
    Gone,
}

impl Trip {
    pub fn plan(content: &Content, seats: usize, rng: &mut GameRng) -> Option<Self> {
        let train = &content.gift_train;
        content.train_runs.then(|| {
            let choices = u64::from(train.last_round - train.first_round) + 1;
            let after = u32::try_from(rng.below(choices)).unwrap_or(0);
            let seat = usize::try_from(rng.below(seats as u64)).unwrap_or(0);
            Self {
                comes_at: (train.first_round + after, seat),
                gifts: BTreeMap::new(),
                lucky: BTreeSet::new(),
                stage: Stage::Waiting,
            }
        })
    }
}

impl Game {
    /// The turn has just got to a seat: the train may come, or come back.
    pub(super) fn run_train(&mut self, seat: usize, events: &mut Vec<GameEvent>) -> Outcome {
        let rounds = self.content.gift_train.rounds;
        let Some(trip) = &self.trip else {
            return Ok(());
        };
        let (round, first) = trip.comes_at;
        match trip.stage {
            Stage::Waiting if (self.round, seat) >= (round, first) => self.bring_gifts(events),
            Stage::Here if (self.round, seat) >= (round + rounds, first) => {
                self.take_gifts_back(events)
            }
            _ => Ok(()),
        }
    }

    /// For the developer mode, at any moment and as often as wanted.
    pub(super) fn call_train(&mut self, arrives: bool, events: &mut Vec<GameEvent>) -> Outcome {
        if !arrives {
            let is_here = self.trip.as_ref().is_some_and(|it| it.stage == Stage::Here);
            return if is_here {
                self.take_gifts_back(events)
            } else {
                Err(RuleError::ItemUnavailable.into())
            };
        }
        let seat = self.players.iter().position(|it| it.id == self.turn);
        self.trip = Some(Trip {
            comes_at: (self.round, seat.unwrap_or(0)),
            gifts: BTreeMap::new(),
            lucky: BTreeSet::new(),
            stage: Stage::Waiting,
        });
        self.bring_gifts(events)
    }

    fn bring_gifts(&mut self, events: &mut Vec<GameEvent>) -> Outcome {
        let content = Arc::clone(&self.content);
        let taken: BTreeSet<usize> = self
            .players
            .iter()
            .filter(|player| !player.is_out)
            .map(|player| player.position)
            .collect();
        // The corners are special, and nobody sees a box under a pawn.
        let mut free: Vec<usize> = (0..content.board.spaces.len())
            .filter(|space| !taken.contains(space) && can_have_gift(&content.board.spaces[*space]))
            .collect();
        self.rng.shuffle(&mut free);
        free.truncate(self.active_count() * usize::from(content.gift_train.per_player));
        let Some(&golden) = free.first() else {
            return Ok(());
        };
        if let Some(trip) = &mut self.trip {
            trip.stage = Stage::Here;
            trip.gifts = free.iter().map(|&space| (space, space == golden)).collect();
        }
        free.sort_unstable();
        events.push(GameEvent::GiftTrainArrived {
            gifts: free,
            golden,
        });
        Ok(())
    }

    fn take_gifts_back(&mut self, events: &mut Vec<GameEvent>) -> Outcome {
        let amount = self.content.gift_train.consolation;
        let Some(trip) = &mut self.trip else {
            return Ok(());
        };
        trip.stage = Stage::Gone;
        let left = std::mem::take(&mut trip.gifts).into_keys().collect();
        let lucky = std::mem::take(&mut trip.lucky);
        let players = self.players.iter().filter(|player| !player.is_out);
        let consoled: Vec<PlayerId> = players
            .map(|player| player.id)
            .filter(|id| !lucky.contains(id))
            .collect();
        for &player in &consoled {
            self.pay(Account::Bank, Account::Player(player), amount)?;
        }
        events.push(GameEvent::GiftTrainLeft {
            left,
            consoled,
            amount,
        });
        Ok(())
    }

    /// The player in turn goes over these spaces, in this order. Only one present in each turn:
    /// the golden one, if it is there, or the first.
    pub(super) fn pick_gift(
        &mut self,
        actor: PlayerId,
        path: &[usize],
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        if self.has_gift || actor != self.turn {
            return Ok(());
        }
        let Some(trip) = &mut self.trip else {
            return Ok(());
        };
        let on_the_way = |wanted: bool| {
            let mut spaces = path.iter().copied();
            spaces.find(|space| trip.gifts.get(space) == Some(&wanted))
        };
        let Some(space) = on_the_way(true).or_else(|| on_the_way(false)) else {
            return Ok(());
        };
        let is_golden = trip.gifts.remove(&space).unwrap_or(false);
        self.has_gift = true;
        let gift = if is_golden {
            Gift::Golden
        } else {
            self.unpack()
        };
        self.open_gift(actor, space, gift, events)
    }

    /// One of the ordinary presents, by its weight.
    fn unpack(&mut self) -> Gift {
        let content = Arc::clone(&self.content);
        let gifts = &content.gift_train.gifts;
        let total: u64 = gifts.iter().map(|it| u64::from(it.weight)).sum();
        let mut left = self.rng.below(total.max(1));
        for packed in gifts {
            let weight = u64::from(packed.weight);
            if left < weight {
                return packed.gift;
            }
            left -= weight;
        }
        Gift::Cash {
            amount: content.gift_train.consolation,
        }
    }

    pub(super) fn open_gift(
        &mut self,
        actor: PlayerId,
        space: usize,
        gift: Gift,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        if let Some(trip) = &mut self.trip {
            trip.lucky.insert(actor);
        }
        let opened = match gift {
            Gift::Cash { amount } => self.give_cash(actor, amount)?,
            Gift::Works { otherwise } => match self.raise_for_free(actor)? {
                Some(raised) => raised,
                None => self.give_cash(actor, otherwise)?,
            },
            Gift::Rents { visits } => {
                let player = self.player_mut(actor)?;
                player.gift_rents = player.gift_rents.saturating_add(visits);
                OpenedGift::Rents { visits }
            }
            Gift::Card { otherwise } => {
                if self.give_secret_card(actor)? {
                    OpenedGift::Card
                } else {
                    self.give_cash(actor, otherwise)?
                }
            }
            Gift::Coal { amount } => {
                self.charge(actor, Debt::to(None, amount));
                OpenedGift::Coal { amount }
            }
            Gift::Golden => match self.cheap_free_street() {
                Some(property) => {
                    self.set_owner(property, Some(actor));
                    OpenedGift::Street { property }
                }
                None => {
                    let amount = self.content.gift_train.golden.otherwise;
                    self.give_cash(actor, amount)?
                }
            },
        };
        events.push(GameEvent::GiftOpened {
            player: actor,
            space,
            golden: gift == Gift::Golden,
            gift: opened,
        });
        Ok(())
    }

    fn give_cash(&mut self, player: PlayerId, amount: Money) -> Result<OpenedGift, GameError> {
        self.pay(Account::Bank, Account::Player(player), amount)?;
        Ok(OpenedGift::Cash { amount })
    }

    /// Where there is already something, if there is anywhere. Otherwise houses, which are the
    /// quietest works.
    fn raise_for_free(&mut self, player: PlayerId) -> Result<Option<OpenedGift>, GameError> {
        let max_level = self.content.rules.works.max_level;
        let mut started = Vec::new();
        let mut empty = Vec::new();
        for property in self.owned_by(player) {
            if self.check_street(property).is_err() || self.is_halted(property) {
                continue;
            }
            match self.title(property)?.building {
                Some(building) if building.level < max_level => started.push(property),
                None => empty.push(property),
                Some(_) => {}
            }
        }
        let mut choices = if started.is_empty() { empty } else { started };
        self.rng.shuffle(&mut choices);
        let Some(property) = choices.pop() else {
            return Ok(None);
        };
        let title = self.title_mut(property)?;
        let building = title.building.map_or(
            Building {
                kind: WorksKind::Residential,
                level: 1,
            },
            |it| Building {
                level: it.level + 1,
                ..it
            },
        );
        title.building = Some(building);
        Ok(Some(OpenedGift::Works {
            property,
            kind: building.kind,
            level: building.level,
        }))
    }

    /// Not when the hand is full: the space where the pawn stops may bring one more.
    fn give_secret_card(&mut self, player: PlayerId) -> Result<bool, GameError> {
        let content = Arc::clone(&self.content);
        if self.player(player)?.hand.len() >= usize::from(content.rules.hand_limit) {
            return Ok(false);
        }
        let is_secret = |id| {
            let card = content.chance.get(id);
            card.is_some_and(|it| !matches!(it.kind, CardKind::Immediate(_)))
        };
        let Some(card) = self.deck.draw_where(&mut self.rng, is_secret) else {
            return Ok(false);
        };
        self.player_mut(player)?.hand.push(card);
        Ok(true)
    }

    fn cheap_free_street(&mut self) -> Option<PropertyId> {
        let mut free: Vec<PropertyId> = self
            .property_ids()
            .filter(|&id| self.owner_of(id).is_none() && self.check_street(id).is_ok())
            .collect();
        free.sort_by_key(|&id| self.quote(id));
        let part = self.content.gift_train.golden.cheapest.0;
        let part = usize::try_from(part).unwrap_or(0);
        free.truncate((free.len() * part).div_ceil(10_000));
        self.rng.shuffle(&mut free);
        free.pop()
    }

    /// The bank gives the money and it goes straight to the owner and the partners.
    pub(super) fn cover_rent(
        &mut self,
        visitor: PlayerId,
        property: PropertyId,
        debt: Debt,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        self.player_mut(visitor)?.gift_rents -= 1;
        self.pay(Account::Bank, Account::Player(visitor), debt.amount)?;
        events.push(GameEvent::RentCovered {
            player: visitor,
            property,
            amount: debt.amount,
        });
        self.collect(visitor, debt, events)
    }

    pub(crate) fn gift_train_view(&self) -> Option<GiftTrainView> {
        let trip = self.trip.as_ref().filter(|it| it.stage == Stage::Here)?;
        let mut golden = trip.gifts.iter().filter(|&(_, &is_golden)| is_golden);
        Some(GiftTrainView {
            gifts: trip.gifts.keys().copied().collect(),
            golden: golden.next().map(|(&space, _)| space),
            rounds_left: (trip.comes_at.0 + self.content.gift_train.rounds)
                .saturating_sub(self.round)
                .max(1),
        })
    }

    pub(super) fn check_gift_invariants(&self) -> Result<(), String> {
        let Some(trip) = &self.trip else {
            return Ok(());
        };
        let spaces = &self.content.board.spaces;
        let mut places = trip.gifts.keys();
        if places.any(|&space| !spaces.get(space).is_some_and(can_have_gift)) {
            return Err(format!("a present fell in the wrong place: {trip:?}"));
        }
        if trip.stage != Stage::Here && !trip.gifts.is_empty() {
            return Err(format!("presents without a train: {trip:?}"));
        }
        Ok(())
    }
}

const fn can_have_gift(space: &Space) -> bool {
    !matches!(
        space,
        Space::Start { .. } | Space::Jail { .. } | Space::Rest { .. } | Space::GoToJail { .. }
    )
}
