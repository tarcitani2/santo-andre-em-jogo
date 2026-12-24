//! Chance cards: drawing, the secret hand, sabotage and the time to react to it.

use std::sync::Arc;

use sa_contracts::Terms;
use sa_domain::{CardId, LogicalTime, PlayerId, PropertyId};
use sa_economy::Account;

use super::{Debt, Game, Outcome, Phase};
use crate::{
    AdvantageEffect, AttackView, CardKind, CardView, DefenseEffect, EffectView, GameError,
    GameEvent, ImmediateEffect, ReleaseReason, RuleError, SabotageEffect,
};

/// A sabotage on the table. It happens at `closes_at` unless somebody blocks it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) struct Attack {
    pub by: PlayerId,
    card: CardId,
    property: PropertyId,
    pub closes_at: LogicalTime,
}

/// The effect of a card over a street.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) struct Mark {
    pub card: CardId,
    /// The effect loses one round each time the turn gets to this seat.
    pub by: PlayerId,
    pub rounds_left: u8,
}

impl Game {
    pub(super) fn draw_chance(
        &mut self,
        actor: PlayerId,
        events: &mut Vec<GameEvent>,
    ) -> Result<Phase, GameError> {
        let content = Arc::clone(&self.content);
        let drawn = self.deck.draw(&mut self.rng);
        let Some((id, card)) = drawn.and_then(|id| Some((id, content.chance.get(id)?))) else {
            return Ok(Phase::AwaitingEndTurn);
        };
        let CardKind::Immediate(effect) = card.kind else {
            // The table only learns that there is one more card in that hand.
            self.player_mut(actor)?.hand.push(id);
            events.push(GameEvent::CardDrawn {
                player: actor,
                code: None,
            });
            return Ok(Phase::AwaitingEndTurn);
        };
        self.deck.discard(id);
        events.push(GameEvent::CardDrawn {
            player: actor,
            code: Some(card.code.clone()),
        });
        self.apply_immediate(actor, &card.code, effect, events)
    }

    fn apply_immediate(
        &mut self,
        actor: PlayerId,
        code: &str,
        effect: ImmediateEffect,
        events: &mut Vec<GameEvent>,
    ) -> Result<Phase, GameError> {
        let others: Vec<PlayerId> = self
            .players
            .iter()
            .map(|player| player.id)
            .filter(|&id| id != actor && self.is_active(id))
            .collect();
        let count = u32::try_from(others.len()).unwrap_or(u32::MAX);
        let amount = match effect {
            ImmediateEffect::Receive { amount } | ImmediateEffect::Pay { amount } => Some(amount),
            ImmediateEffect::PayEach { amount } | ImmediateEffect::ReceiveFromEach { amount } => {
                Some(amount.times(count)?)
            }
            ImmediateEffect::PayPerLevel { amount } => Some(amount.times(self.levels_of(actor))?),
            _ => None,
        };
        events.push(GameEvent::CardEffect {
            player: actor,
            code: code.into(),
            amount,
        });
        let total = amount.unwrap_or_default();
        let spaces = self.content.board.spaces.len();
        let position = self.player(actor)?.position;
        match effect {
            ImmediateEffect::Receive { amount } => {
                self.pay(Account::Bank, Account::Player(actor), amount)?;
            }
            ImmediateEffect::Pay { .. } | ImmediateEffect::PayPerLevel { .. } => {
                self.charge(actor, Debt::to(None, total));
            }
            ImmediateEffect::PayEach { amount } => {
                for other in others {
                    self.charge(actor, Debt::to(Some(other), amount));
                }
            }
            ImmediateEffect::ReceiveFromEach { amount } => {
                for other in others {
                    self.demand(other, Debt::to(Some(actor), amount), events)?;
                }
            }
            ImmediateEffect::GoToJail => self.send_to_jail(actor, events)?,
            ImmediateEffect::GoToStart => return self.move_forward(actor, 0, events),
            ImmediateEffect::GoToCompany { sector } => {
                if let Some(company) = self.content.board.company(sector) {
                    let space = self.content.board.properties()[company.index()].space;
                    return self.move_forward(actor, space, events);
                }
            }
            ImmediateEffect::Walk { steps } => {
                let distance = usize::from(steps.unsigned_abs()) % spaces;
                if steps >= 0 {
                    return self.move_forward(actor, (position + distance) % spaces, events);
                }
                let to = (position + spaces - distance) % spaces;
                self.move_to(actor, to);
                events.push(GameEvent::PlayerMoved {
                    player: actor,
                    from: position,
                    to,
                });
                return self.resolve_space(actor, to, events);
            }
        }
        Ok(Phase::AwaitingEndTurn)
    }

    /// Goes around to `space`, with the salary if the start is on the way.
    fn move_forward(
        &mut self,
        actor: PlayerId,
        space: usize,
        events: &mut Vec<GameEvent>,
    ) -> Result<Phase, GameError> {
        let from = self.player(actor)?.position;
        events.push(GameEvent::PlayerMoved {
            player: actor,
            from,
            to: space,
        });
        let spaces = self.content.board.spaces.len();
        self.walk(actor, (space + spaces - from) % spaces, events)
    }

    pub(super) fn play_card(
        &mut self,
        actor: PlayerId,
        card: CardId,
        target_property: Option<PropertyId>,
        target_player: Option<PlayerId>,
        now: LogicalTime,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        self.check_management(actor)?;
        let content = Arc::clone(&self.content);
        let definition = self.check_card(actor, card).and_then(|()| {
            let known = content.chance.get(card);
            known.ok_or(RuleError::UnknownCard)
        })?;
        let is_promised = |terms: &Terms| {
            terms.gives.cards.contains(&card) || terms.receives.cards.contains(&card)
        };
        if self.is_in_dispute(is_promised) {
            return Err(RuleError::WindowOpen.into());
        }
        let target = || target_property.ok_or(RuleError::InvalidTarget);
        match definition.kind {
            CardKind::Immediate(_) => return Err(RuleError::UnknownCard.into()),
            CardKind::Defense(DefenseEffect::BlockSabotage) => {
                return Err(RuleError::OnlyInReaction.into());
            }
            CardKind::Defense(DefenseEffect::LeaveJail) => {
                let prisoner = target_player.unwrap_or(actor);
                if self.player(prisoner)?.jailed.is_none() {
                    return Err(RuleError::NotJailed.into());
                }
                self.release(prisoner, None, ReleaseReason::Card, events)?;
            }
            CardKind::Sabotage(effect) => {
                // One countdown at a time, so that everybody can follow it.
                if self.window_is_open() {
                    return Err(RuleError::WindowOpen.into());
                }
                let property = target()?;
                self.check_sabotage(actor, property, effect)?;
                self.use_card(actor, card)?;
                self.attack = Some(Attack {
                    by: actor,
                    card,
                    property,
                    closes_at: now.plus(content.rules.reaction_window_ms),
                });
                events.push(GameEvent::AttackOpened {
                    by: actor,
                    code: definition.code.clone(),
                    target_property: Some(property),
                    target_player: self.title(property)?.owner,
                });
                return Ok(());
            }
            CardKind::Advantage(AdvantageEffect::FreeRent) => {
                let player = self.player_mut(actor)?;
                player.free_rents = player.free_rents.saturating_add(1);
            }
            CardKind::Advantage(AdvantageEffect::Street(effect)) => {
                let property = target()?;
                self.check_owner(actor, property)?;
                self.check_street(property)?;
                self.mark(property, card, actor, effect.rounds)?;
            }
        }
        self.use_card(actor, card)?;
        events.push(GameEvent::CardEffect {
            player: actor,
            code: definition.code.clone(),
            amount: None,
        });
        Ok(())
    }

    /// Anyone but the attacker may protect the target.
    pub(super) fn use_defense(
        &mut self,
        actor: PlayerId,
        card: CardId,
        now: LogicalTime,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        let attack = self.attack.ok_or(RuleError::NoAttack)?;
        if attack.by == actor || now >= attack.closes_at {
            return Err(RuleError::NoAttack.into());
        }
        self.check_card(actor, card)?;
        let blocks = CardKind::Defense(DefenseEffect::BlockSabotage);
        if self
            .content
            .chance
            .get(card)
            .is_none_or(|it| it.kind != blocks)
        {
            return Err(RuleError::NotADefense.into());
        }
        self.use_card(actor, card)?;
        self.attack = None;
        events.push(GameEvent::AttackBlocked { by: actor });
        Ok(())
    }

    pub(super) fn discard_card(
        &mut self,
        actor: PlayerId,
        card: CardId,
        events: &mut Vec<GameEvent>,
    ) -> Outcome {
        self.check_turn(actor)?;
        if self.phase != Phase::AwaitingDiscard {
            return Err(RuleError::WrongPhase.into());
        }
        self.check_card(actor, card)?;
        self.use_card(actor, card)?;
        self.proceed(self.next_phase, events)
    }

    /// Applies the sabotage whose time to react is over.
    pub(super) fn close_attack(&mut self, now: LogicalTime, events: &mut Vec<GameEvent>) {
        let expired = self.attack.take_if(|attack| now >= attack.closes_at);
        let Some(attack) = expired else { return };
        // The target may have left the match meanwhile. Then nothing happens.
        let _ = self.land_attack(attack, events);
    }

    fn land_attack(&mut self, attack: Attack, events: &mut Vec<GameEvent>) -> Outcome {
        let content = Arc::clone(&self.content);
        let card = content
            .chance
            .get(attack.card)
            .ok_or(RuleError::UnknownCard)?;
        let CardKind::Sabotage(effect) = card.kind else {
            return Ok(());
        };
        self.check_sabotage(attack.by, attack.property, effect)?;
        let title = self.title(attack.property)?;
        let victim = title.owner.ok_or(RuleError::InvalidTarget)?;
        let levels = title.building.map_or(0, |building| building.level);
        events.push(GameEvent::AttackLanded {
            code: card.code.clone(),
            target_property: Some(attack.property),
            target_player: Some(victim),
        });
        match effect {
            SabotageEffect::Street(effect) => {
                self.mark(attack.property, attack.card, attack.by, effect.rounds)
            }
            SabotageEffect::FinePerLevel { amount } => {
                let fine = amount.times(u32::from(levels))?;
                events.push(GameEvent::CardEffect {
                    player: victim,
                    code: card.code.clone(),
                    amount: Some(fine),
                });
                self.demand(victim, Debt::to(None, fine), events)
            }
        }
    }

    /// Playing the same card again on a street renews the effect instead of adding to it.
    fn mark(&mut self, property: PropertyId, card: CardId, by: PlayerId, rounds: u8) -> Outcome {
        let content = Arc::clone(&self.content);
        let marks = &mut self.title_mut(property)?.marks;
        marks.retain(|mark| content.chance.get(mark.card) != content.chance.get(card));
        marks.push(Mark {
            card,
            by,
            rounds_left: rounds,
        });
        Ok(())
    }

    /// The turn got to this seat: what it caused gets closer to the end.
    pub(super) fn age_marks(&mut self, seat: PlayerId) {
        for title in &mut self.titles {
            for mark in title.marks.iter_mut().filter(|mark| mark.by == seat) {
                mark.rounds_left = mark.rounds_left.saturating_sub(1);
            }
            title.marks.retain(|mark| mark.rounds_left > 0);
        }
    }

    pub(super) fn hand_is_over_limit(&self, player: PlayerId) -> bool {
        self.player(player)
            .is_ok_and(|it| it.hand.len() > usize::from(self.content.rules.hand_limit))
    }

    /// Private: the cards of this player.
    pub(crate) fn cards_of(&self, player: PlayerId) -> Vec<CardView> {
        let hand = self.player(player).map_or(&[][..], |it| &it.hand);
        hand.iter().filter_map(|&id| self.card_view(id)).collect()
    }

    pub(crate) fn attack_view(&self, now: LogicalTime) -> Option<AttackView> {
        let attack = self.attack?;
        Some(AttackView {
            by: attack.by,
            code: self.card_view(attack.card)?.code,
            target_property: Some(attack.property),
            target_player: self.title(attack.property).ok()?.owner,
            remaining_ms: now.millis_until(attack.closes_at),
        })
    }

    pub(super) fn card_view(&self, id: CardId) -> Option<CardView> {
        let code = self.content.chance.get(id)?.code.clone();
        Some(CardView { id, code })
    }

    pub(super) fn effect_view(&self, mark: &Mark) -> Option<EffectView> {
        Some(EffectView {
            code: self.card_view(mark.card)?.code,
            rounds_left: mark.rounds_left,
        })
    }

    pub(super) fn levels_of(&self, player: PlayerId) -> u32 {
        self.titles
            .iter()
            .filter(|title| title.owner == Some(player))
            .filter_map(|title| title.building)
            .map(|building| u32::from(building.level))
            .sum()
    }

    fn check_sabotage(
        &self,
        by: PlayerId,
        property: PropertyId,
        effect: SabotageEffect,
    ) -> Result<(), RuleError> {
        self.check_street(property)?;
        let title = self.title(property)?;
        let needs_works = matches!(effect, SabotageEffect::FinePerLevel { .. });
        let is_target = title.owner.is_some_and(|owner| owner != by);
        if is_target && (title.building.is_some() || !needs_works) {
            Ok(())
        } else {
            Err(RuleError::InvalidTarget)
        }
    }

    fn check_card(&self, player: PlayerId, card: CardId) -> Result<(), RuleError> {
        if self.player(player)?.hand.contains(&card) {
            Ok(())
        } else {
            Err(RuleError::UnknownCard)
        }
    }

    fn use_card(&mut self, player: PlayerId, card: CardId) -> Outcome {
        self.player_mut(player)?.hand.retain(|&id| id != card);
        self.deck.discard(card);
        Ok(())
    }
}
