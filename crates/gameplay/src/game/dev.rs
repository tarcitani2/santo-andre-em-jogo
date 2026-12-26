//! Shortcuts of the developer mode: they arrange the table without playing up to that point.
//! From there on the ordinary rules run. Only a room opened for development accepts them.

use std::sync::Arc;

use sa_domain::{Dice, GameRng, Money, PlayerId, PropertyId};
use sa_economy::Account;
use serde::{Deserialize, Serialize};

use super::{Building, Game, Outcome, Phase};
use crate::{FinishReason, GameError, GameEvent, Gift, ReleaseReason, RuleError};

/// One change made by hand.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "set", rename_all = "snake_case", deny_unknown_fields)]
pub enum TableChange {
    Cash {
        player: PlayerId,
        amount: Money,
    },
    Owner {
        property: PropertyId,
        owner: Option<PlayerId>,
    },
    Works {
        property: PropertyId,
        building: Option<Building>,
    },
    /// Puts a copy that is still in the deck in somebody's hand.
    Card {
        player: PlayerId,
        code: String,
    },
    /// Moves a pawn. Nothing happens at the new space.
    Place {
        player: PlayerId,
        space: usize,
    },
    /// Whoever is in turn stops at `space`, with everything that follows from it.
    Land {
        space: usize,
    },
    /// Whoever is in turn draws this chance card.
    Draw {
        code: String,
    },
    CityEvent {
        code: String,
    },
    /// The Christmas train comes now, or comes back for the presents.
    Train {
        arrives: bool,
    },
    /// Whoever is in turn opens this present.
    Gift {
        gift: Gift,
    },
    Jail {
        player: PlayerId,
        jailed: bool,
    },
    /// Whose turn it is, about to roll.
    Turn {
        player: PlayerId,
    },
    /// What the next roll will show.
    NextDice {
        dice: Dice,
    },
    Finish {
        winner: PlayerId,
    },
}

impl Game {
    /// Applies one change entirely or not at all. The result is a table that a real match
    /// could reach, so every invariant still holds.
    pub fn arrange(&mut self, change: &TableChange) -> Result<Vec<GameEvent>, GameError> {
        if self.is_finished() {
            return Err(RuleError::MatchFinished.into());
        }
        let mut next = self.clone();
        let mut events = Vec::new();
        next.apply_change(change, &mut events)?;
        next.drop_broken_offers(&mut events);
        *self = next;
        Ok(events)
    }

    fn apply_change(&mut self, change: &TableChange, events: &mut Vec<GameEvent>) -> Outcome {
        match change {
            &TableChange::Cash { player, amount } => self.set_balance(player, amount),
            &TableChange::Owner { property, owner } => {
                if let Some(owner) = owner {
                    self.check_active(owner)?;
                }
                self.title(property)?;
                for loan in &mut self.loans {
                    loan.collateral = loan.collateral.filter(|&it| it != property);
                }
                self.set_owner(property, owner);
                Ok(())
            }
            &TableChange::Works { property, building } => {
                self.check_street(property)?;
                let levels = 1..=self.content.rules.works.max_level;
                if building.is_some_and(|it| !levels.contains(&it.level)) {
                    return Err(RuleError::MaxLevel.into());
                }
                let title = self.title_mut(property)?;
                if title.owner.is_none() {
                    return Err(RuleError::InvalidTarget.into());
                }
                title.building = building;
                Ok(())
            }
            TableChange::Card { player, code } => self.give_card(*player, code),
            &TableChange::Place { player, space } => {
                self.check_active(player)?;
                self.check_space(space)?;
                self.player_mut(player)?.jailed = None;
                self.move_to(player, space);
                Ok(())
            }
            &TableChange::Land { space } => {
                self.check_space(space)?;
                let actor = self.turn;
                self.discard_excess(actor)?;
                let from = self.player(actor)?.position;
                self.player_mut(actor)?.jailed = None;
                self.move_to(actor, space);
                events.push(GameEvent::PlayerMoved {
                    player: actor,
                    from,
                    to: space,
                });
                let next = self.resolve_space(actor, space, events)?;
                self.proceed(next, events)
            }
            TableChange::Draw { code } => {
                let card = self.find_in_deck(code)?;
                self.deck.put_on_top(card);
                let actor = self.turn;
                self.discard_excess(actor)?;
                self.player_mut(actor)?.jailed = None;
                let next = self.draw_chance(actor, events)?;
                self.proceed(next, events)
            }
            TableChange::CityEvent { code } => {
                let content = Arc::clone(&self.content);
                let found = content.events.iter().position(|it| &it.code == code);
                self.event_deck
                    .put_on_top(found.ok_or(RuleError::UnknownCard)?);
                self.draw_event(self.turn, events)?;
                self.proceed_if_quiet(events)
            }
            &TableChange::Train { arrives } => {
                self.call_train(arrives, events)?;
                self.proceed_if_quiet(events)
            }
            &TableChange::Gift { gift } => {
                let actor = self.turn;
                self.discard_excess(actor)?;
                let space = self.player(actor)?.position;
                self.open_gift(actor, space, gift, events)?;
                self.proceed_if_quiet(events)
            }
            &TableChange::Jail { player, jailed } => {
                self.check_active(player)?;
                if jailed {
                    if player == self.turn
                        && matches!(
                            self.phase,
                            Phase::AwaitingPurchase { .. } | Phase::AwaitingFare { .. }
                        )
                    {
                        self.phase = Phase::AwaitingEndTurn;
                    }
                    self.send_to_jail(player, events)
                } else if self.player(player)?.jailed.is_none() {
                    Err(RuleError::NotJailed.into())
                } else {
                    self.release(player, None, ReleaseReason::Card, events)
                }
            }
            &TableChange::Turn { player } => {
                self.check_active(player)?;
                self.attack = None;
                self.discard_excess(self.turn)?;
                self.turn = player;
                self.visiting = None;
                self.has_built = false;
                self.has_gift = false;
                events.push(GameEvent::TurnStarted { player });
                self.proceed(Phase::AwaitingRoll, events)
            }
            &TableChange::NextDice { dice } => {
                if !dice.iter().all(|face| (1..=6).contains(face)) {
                    return Err(RuleError::InvalidTarget.into());
                }
                // Another point of the same source of numbers: the rules roll as always.
                loop {
                    let start = GameRng::from_seed(self.rng.next_u64());
                    if start.clone().roll() == dice {
                        self.rng = start;
                        return Ok(());
                    }
                }
            }
            &TableChange::Finish { winner } => {
                self.check_active(winner)?;
                self.finish(winner, FinishReason::TimeUp, events);
                Ok(())
            }
        }
    }

    fn set_balance(&mut self, player: PlayerId, amount: Money) -> Outcome {
        self.check_active(player)?;
        let current = self.balance(player);
        if let Ok(missing) = amount.checked_sub(current) {
            return self.pay(Account::Bank, Account::Player(player), missing);
        }
        self.pay(
            Account::Player(player),
            Account::Bank,
            current.checked_sub(amount)?,
        )
    }

    fn give_card(&mut self, player: PlayerId, code: &str) -> Outcome {
        self.check_active(player)?;
        let card = self.find_in_deck(code)?;
        let limit = usize::from(self.content.rules.hand_limit);
        let holder = self.player_mut(player)?;
        if holder.hand.len() >= limit {
            return Err(RuleError::HandFull.into());
        }
        holder.hand.push(card);
        self.deck.take(card);
        Ok(())
    }

    fn find_in_deck(&self, code: &str) -> Result<sa_domain::CardId, RuleError> {
        let is_wanted = |&id: &_| {
            self.content
                .chance
                .get(id)
                .is_some_and(|it| it.code == code)
        };
        if !self.content.chance.ids().any(|id| is_wanted(&id)) {
            return Err(RuleError::UnknownCard);
        }
        self.deck
            .iter()
            .find(is_wanted)
            .ok_or(RuleError::ItemUnavailable)
    }

    /// Only the player in turn may hold one card too many, and only until the turn moves on.
    pub(super) fn discard_excess(&mut self, player: PlayerId) -> Outcome {
        while self.hand_is_over_limit(player) {
            if let Some(card) = self.player_mut(player)?.hand.pop() {
                self.deck.discard(card);
            }
        }
        Ok(())
    }

    fn check_active(&self, player: PlayerId) -> Result<(), RuleError> {
        if self.player(player)?.is_out {
            Err(RuleError::OutOfMatch)
        } else {
            Ok(())
        }
    }

    fn check_space(&self, space: usize) -> Result<(), RuleError> {
        if space < self.content.board.spaces.len() {
            Ok(())
        } else {
            Err(RuleError::InvalidTarget)
        }
    }
}
