//! Movement, purchases from the bank and the order of turns.

use sa_domain::{Money, PlayerId, PropertyId};
use sa_economy::{Account, Transfer};

use super::{Debt, Game, Outcome, Phase};
use crate::{FinishReason, GameError, GameEvent, ReleaseReason, RuleError, Space};

impl Game {
    pub(super) fn roll_dice(&mut self, actor: PlayerId, events: &mut Vec<GameEvent>) -> Outcome {
        self.check_turn(actor)?;
        if !matches!(self.phase, Phase::AwaitingRoll | Phase::AwaitingFare { .. }) {
            return Err(RuleError::WrongPhase.into());
        }
        // Everyone watches a dispute, so the table does not move meanwhile.
        if self.window_is_open() {
            return Err(RuleError::WindowOpen.into());
        }
        if let Phase::AwaitingFare { property } = self.phase {
            return self.roll_fare(property, events);
        }
        let dice = self.rng.roll();
        self.last_dice = Some(dice);
        let jailed = self.player(actor)?.jailed.is_some();
        let from = self.player(actor)?.position;
        if jailed && dice[0] != dice[1] {
            events.push(GameEvent::DiceRolled {
                player: actor,
                dice,
                from,
                to: from,
            });
            self.serve_turn(actor, events)?;
            return self.proceed(Phase::AwaitingEndTurn, events);
        }
        let steps = usize::from(dice[0]) + usize::from(dice[1]);
        events.push(GameEvent::DiceRolled {
            player: actor,
            dice,
            from,
            to: (from + steps) % self.content.board.spaces.len(),
        });
        if jailed {
            self.release(actor, None, ReleaseReason::Dice, events)?;
        }
        let next = self.walk(actor, steps, events)?;
        self.proceed(next, events)
    }

    /// The dice of a visit to a company multiply what each point costs there.
    pub(super) fn roll_fare(
        &mut self,
        property: PropertyId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let player = self.turn;
        let owner = self.title(property)?.owner.filter(|&it| it != player);
        let per_pip = self.rent(property);
        if let Some(owner) = owner.filter(|_| !per_pip.is_zero()) {
            let dice = self.rng.roll();
            self.last_dice = Some(dice);
            let pips = u32::from(dice[0]) + u32::from(dice[1]);
            let amount = per_pip.times(pips).unwrap_or(Money::MAX);
            events.push(GameEvent::FareRolled {
                player,
                owner,
                property,
                dice,
                per_pip,
                amount,
            });
            let debt = Debt {
                property: Some(property),
                ..Debt::to(Some(owner), amount)
            };
            self.charge_rent(player, property, debt, events)?;
        }
        self.proceed(Phase::AwaitingEndTurn, events)
    }

    fn charge_rent(
        &mut self,
        visitor: PlayerId,
        property: PropertyId,
        debt: Debt,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        if debt.amount.is_zero() {
            return Ok(());
        }
        if self.waive_rent(visitor, property, events)? {
            return Ok(());
        }
        if self.player(visitor)?.gift_rents > 0 {
            return self.cover_rent(visitor, property, debt, events);
        }
        self.charge(visitor, debt);
        Ok(())
    }

    /// A contract over this property goes first. The card is worth the same anywhere.
    fn waive_rent(
        &mut self,
        visitor: PlayerId,
        property: PropertyId,
        events: &mut Vec<GameEvent>,
    ) -> Result<bool, GameError> {
        let passes = &mut self.title_mut(property)?.passes;
        let has_pass = passes.contains_key(&visitor);
        passes.entry(visitor).and_modify(|visits| *visits -= 1);
        passes.retain(|_, visits| *visits > 0);
        let player = self.player_mut(visitor)?;
        let has_card = !has_pass && player.free_rents > 0;
        player.free_rents -= u8::from(has_card);
        if has_pass || has_card {
            events.push(GameEvent::RentWaived {
                player: visitor,
                property,
            });
        }
        Ok(has_pass || has_card)
    }

    /// Moves forward, collects the salary at the start and applies the space reached.
    pub(super) fn walk(
        &mut self,
        actor: PlayerId,
        steps: usize,
        events: &mut Vec<GameEvent>,
    ) -> Result<Phase, GameError> {
        let spaces = self.content.board.spaces.len();
        let from = self.player(actor)?.position;
        let reached = from + steps;
        self.move_to(actor, reached % spaces);
        for _ in 0..reached / spaces {
            let amount = self.content.rules.salary;
            self.pay(Account::Bank, Account::Player(actor), amount)?;
            events.push(GameEvent::SalaryPaid {
                player: actor,
                amount,
            });
        }
        let path: Vec<usize> = (from + 1..=reached).map(|it| it % spaces).collect();
        self.pick_gift(actor, &path, events)?;
        self.resolve_space(actor, reached % spaces, events)
    }

    pub(super) fn buy_property(&mut self, actor: PlayerId, events: &mut Vec<GameEvent>) -> Outcome {
        let property = self.check_purchase(actor)?;
        let price = self.quote(property);
        self.pay(Account::Player(actor), Account::Bank, price)?;
        self.set_owner(property, Some(actor));
        self.phase = Phase::AwaitingEndTurn;
        events.push(GameEvent::PropertyBought {
            player: actor,
            property,
            price,
        });
        Ok(())
    }

    pub(super) fn decline_purchase(
        &mut self,
        actor: PlayerId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let property = self.check_purchase(actor)?;
        self.phase = Phase::AwaitingEndTurn;
        events.push(GameEvent::PurchaseDeclined {
            player: actor,
            property,
        });
        Ok(())
    }

    pub(super) fn end_turn(&mut self, actor: PlayerId, events: &mut Vec<GameEvent>) -> Outcome {
        self.check_turn(actor)?;
        if self.phase != Phase::AwaitingEndTurn {
            return Err(RuleError::WrongPhase.into());
        }
        if self.is_under_attack() {
            return Err(RuleError::WindowOpen.into());
        }
        self.pass_turn(events)
    }

    pub(super) fn pay(&mut self, from: Account, to: Account, amount: Money) -> Outcome {
        Ok(self.ledger.apply(&[Transfer { from, to, amount }])?)
    }

    /// Works, partners and passes follow the property to a new owner. The bank keeps none. Permits
    /// are between two people, so they end on both sides: the ones this street had and the ones
    /// that its owner gave.
    pub(super) fn set_owner(&mut self, property: PropertyId, owner: Option<PlayerId>) {
        if self.owner_of(property) != owner {
            for title in &mut self.titles {
                title.permits.remove(&property);
            }
            if let Some(title) = self.titles.get_mut(property.index()) {
                title.permits.clear();
            }
        }
        if self.visiting == Some(property) {
            // Whoever gets it was not visiting a street of their own.
            self.visiting = None;
        }
        if let Some(title) = self.titles.get_mut(property.index()) {
            title.owner = owner;
            match owner {
                // Nobody is a partner or a guest at home.
                Some(owner) => {
                    title.shares.remove(&owner);
                    title.passes.remove(&owner);
                }
                None => {
                    title.building = None;
                    title.shares.clear();
                    title.passes.clear();
                }
            }
        }
    }

    /// Applies the space where the player stopped and tells what the turn does next.
    pub(super) fn resolve_space(
        &mut self,
        actor: PlayerId,
        space: usize,
        events: &mut Vec<GameEvent>,
    ) -> Result<Phase, GameError> {
        // Whoever came from another way still finds what is here.
        self.pick_gift(actor, &[space], events)?;
        if let Some(property) = self.content.board.property_at(space) {
            let owner = self.title(property)?.owner;
            self.visiting = (owner == Some(actor)).then_some(property);
            if owner.is_none() {
                return Ok(Phase::AwaitingPurchase { property });
            }
            if owner != Some(actor) {
                let rent = self.rent(property);
                if self.content.board.neighborhood_of(property).is_none() {
                    if rent.is_zero() || self.waive_rent(actor, property, events)? {
                        return Ok(Phase::AwaitingEndTurn);
                    }
                    return Ok(Phase::AwaitingFare { property });
                }
                let debt = Debt {
                    property: Some(property),
                    ..Debt::to(owner, rent)
                };
                self.charge_rent(actor, property, debt, events)?;
            }
            return Ok(Phase::AwaitingEndTurn);
        }
        match self.content.board.spaces[space] {
            Space::Tax { amount, .. } => {
                self.charge(actor, Debt::to(None, amount));
            }
            Space::Refund { amount, .. } => {
                self.pay(Account::Bank, Account::Player(actor), amount)?;
                events.push(GameEvent::RefundPaid {
                    player: actor,
                    amount,
                });
            }
            Space::Chance { .. } => return self.draw_chance(actor, events),
            Space::CityEvent { .. } => self.draw_event(actor, events)?,
            Space::GoToJail { .. } => self.send_to_jail(actor, events)?,
            _ => {}
        }
        Ok(Phase::AwaitingEndTurn)
    }

    pub(super) fn pass_turn(&mut self, events: &mut Vec<GameEvent>) -> Outcome {
        let seats = self.players.len();
        let current = self
            .players
            .iter()
            .position(|player| player.id == self.turn)
            .unwrap_or(0);
        let next = (1..=seats)
            .map(|step| (current + step) % seats)
            .find(|&seat| !self.players[seat].is_out);
        let Some(next) = next else { return Ok(()) };
        self.turn = self.players[next].id;
        if self.active_count() == 1 {
            self.finish(self.turn, FinishReason::LastStanding, events);
            return Ok(());
        }
        if next <= current {
            self.round += 1;
            events.push(GameEvent::RoundStarted { round: self.round });
        }
        // Seats without a player also count, or their effects would last forever.
        for step in 1..=(next + seats - current - 1) % seats + 1 {
            let seat = self.players[(current + step) % seats].id;
            self.age_marks(seat);
            self.age_events(seat, events);
            self.renew_talks(seat);
        }
        self.run_train(next, events)?;
        self.visiting = None;
        self.has_built = false;
        self.has_gift = false;
        self.debt_deadline = None;
        events.push(GameEvent::TurnStarted { player: self.turn });
        self.charge_installments(self.turn);
        self.proceed(Phase::AwaitingRoll, events)
    }

    pub(super) fn move_to(&mut self, actor: PlayerId, position: usize) {
        if let Some(player) = self.players.iter_mut().find(|player| player.id == actor) {
            player.position = position;
        }
        if actor == self.turn {
            // Only resolving the space reached may say that it is a visit home.
            self.visiting = None;
        }
    }

    pub(super) fn check_turn(&self, actor: PlayerId) -> Result<(), RuleError> {
        if self.turn == actor {
            Ok(())
        } else {
            Err(RuleError::NotYourTurn)
        }
    }

    fn check_purchase(&self, actor: PlayerId) -> Result<PropertyId, RuleError> {
        self.check_turn(actor)?;
        match self.phase {
            Phase::AwaitingPurchase { property } => Ok(property),
            _ => Err(RuleError::WrongPhase),
        }
    }
}
