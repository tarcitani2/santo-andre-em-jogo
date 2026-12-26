//! Chance cards: drawing, the secret hand, sabotage and the time to react to it.

use std::sync::Arc;

use sa_contracts::Terms;
use sa_domain::{CardId, LogicalTime, Money, PlayerId, PropertyId};
use sa_economy::Account;

use super::{Debt, Game, Outcome, Phase};
use crate::{
    AdvantageEffect, AttackView, CardKind, CardView, DefenseEffect, EffectView, GameError,
    GameEvent, ImmediateEffect, PropertyKind, ReleaseReason, RuleError, SabotageEffect, Space,
};

/// A sabotage on the table. It happens at `closes_at` unless somebody blocks it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) struct Attack {
    pub by: PlayerId,
    card: CardId,
    pub property: Option<PropertyId>,
    pub target_player: Option<PlayerId>,
    pub closes_at: LogicalTime,
    /// Where the target was. The arrest happens at once, and blocking it takes them back.
    arrested_at: Option<usize>,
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
        let coin_won = match effect {
            ImmediateEffect::CoinFlip { .. } => Some(self.rng.below(2) == 0),
            _ => None,
        };
        let amount = match effect {
            ImmediateEffect::Receive { amount } | ImmediateEffect::Pay { amount } => Some(amount),
            ImmediateEffect::PayEach { amount } | ImmediateEffect::ReceiveFromEach { amount } => {
                Some(amount.times(count)?)
            }
            ImmediateEffect::PayPerLevel { amount } => Some(amount.times(self.levels_of(actor))?),
            ImmediateEffect::RandomTransfer { amount, .. } => Some(if others.is_empty() {
                Money::ZERO
            } else {
                amount
            }),
            ImmediateEffect::CoinFlip { win, lose } => {
                Some(if coin_won.unwrap_or(false) { win } else { lose })
            }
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
            ImmediateEffect::RandomTransfer { amount, incoming } => {
                if let Some(&other) = self.pick_random(&others) {
                    if incoming {
                        self.demand(other, Debt::to(Some(actor), amount), events)?;
                    } else {
                        self.charge(actor, Debt::to(Some(other), amount));
                    }
                }
            }
            ImmediateEffect::CoinFlip { win, lose } => {
                if coin_won.unwrap_or(false) {
                    self.pay(Account::Bank, Account::Player(actor), win)?;
                } else {
                    self.charge(actor, Debt::to(None, lose));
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
            ImmediateEffect::TeleportRandom => {
                let candidates: Vec<usize> = (0..spaces)
                    .filter(|&index| {
                        index != position
                            && !matches!(
                                self.content.board.spaces[index],
                                Space::Chance { .. } | Space::Start { .. }
                            )
                    })
                    .collect();
                if let Some(&to) = self.pick_random(&candidates) {
                    self.move_to(actor, to);
                    events.push(GameEvent::PlayerMoved {
                        player: actor,
                        from: position,
                        to,
                    });
                    return self.resolve_space(actor, to, events);
                }
            }
            ImmediateEffect::SwapPosition => {
                let free_rivals: Vec<PlayerId> = others
                    .iter()
                    .copied()
                    .filter(|&id| self.player(id).is_ok_and(|player| player.jailed.is_none()))
                    .collect();
                if let Some(&other) = self.pick_random(&free_rivals) {
                    let other_pos = self.player(other)?.position;
                    self.move_to(actor, other_pos);
                    self.move_to(other, position);
                    events.push(GameEvent::PlayerMoved {
                        player: actor,
                        from: position,
                        to: other_pos,
                    });
                    events.push(GameEvent::PlayerMoved {
                        player: other,
                        from: other_pos,
                        to: position,
                    });
                    if !matches!(self.content.board.spaces[other_pos], Space::Chance { .. }) {
                        return self.resolve_space(actor, other_pos, events);
                    }
                }
            }
            ImmediateEffect::GoToRandomRivalStreet => {
                let rival_streets: Vec<PropertyId> = self
                    .property_ids()
                    .filter(|&property| {
                        let is_street = self.content.board.neighborhood_of(property).is_some();
                        let owner = self.title(property).ok().and_then(|title| title.owner);
                        is_street && owner.is_some_and(|id| id != actor && self.is_active(id))
                    })
                    .collect();
                let target = self.pick_random(&rival_streets).copied().or_else(|| {
                    self.content
                        .board
                        .properties()
                        .iter()
                        .enumerate()
                        .filter(|(_, item)| matches!(item.kind, PropertyKind::Street { .. }))
                        .map(|(index, _)| PropertyId(u8::try_from(index).unwrap_or(0)))
                        .next_back()
                });
                if let Some(property) = target {
                    let to = self.content.board.properties()[property.index()].space;
                    self.move_to(actor, to);
                    events.push(GameEvent::PlayerMoved {
                        player: actor,
                        from: position,
                        to,
                    });
                    return self.resolve_space(actor, to, events);
                }
            }
        }
        Ok(Phase::AwaitingEndTurn)
    }

    fn pick_random<'a, T>(&mut self, items: &'a [T]) -> Option<&'a T> {
        if items.is_empty() {
            return None;
        }
        let index = usize::try_from(self.rng.below(items.len() as u64)).unwrap_or(0);
        items.get(index)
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
        let is_disputed = |terms: &Terms| {
            terms.gives.cards.contains(&card) || terms.receives.cards.contains(&card)
        };
        if self.is_in_dispute(is_disputed) {
            return Err(RuleError::WindowOpen.into());
        }
        let target = || target_property.ok_or(RuleError::InvalidTarget);
        match definition.kind {
            CardKind::Immediate(_) => return Err(RuleError::UnknownCard.into()),
            CardKind::Defense(
                DefenseEffect::BlockSabotage | DefenseEffect::CounterSabotage { .. },
            ) => {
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
                if effect.targets_player() {
                    let victim = target_player.ok_or(RuleError::InvalidTarget)?;
                    self.check_player_sabotage(actor, victim, effect)?;
                    self.use_card(actor, card)?;
                    let is_arrest = effect == SabotageEffect::SendToJail;
                    let position = self.player(victim)?.position;
                    self.attack = Some(Attack {
                        by: actor,
                        card,
                        property: None,
                        target_player: Some(victim),
                        closes_at: now.plus(content.rules.reaction_window_ms),
                        arrested_at: is_arrest.then_some(position),
                    });
                    events.push(GameEvent::AttackOpened {
                        by: actor,
                        code: definition.code.clone(),
                        target_property: None,
                        target_player: Some(victim),
                    });
                    if is_arrest {
                        self.send_to_jail(victim, events)?;
                    }
                    return Ok(());
                }
                let property = target()?;
                self.check_sabotage(actor, property, effect)?;
                self.use_card(actor, card)?;
                self.attack = Some(Attack {
                    by: actor,
                    card,
                    property: Some(property),
                    target_player: self.title(property)?.owner,
                    closes_at: now.plus(content.rules.reaction_window_ms),
                    arrested_at: None,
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
            CardKind::Advantage(AdvantageEffect::GoToFreeStreet) => {
                self.check_free(actor)?;
                if self.window_is_open() {
                    return Err(RuleError::WindowOpen.into());
                }
                let property = target()?;
                self.check_street(property)?;
                if self.title(property)?.owner.is_some() {
                    return Err(RuleError::InvalidTarget.into());
                }
                let from = self.player(actor)?.position;
                let to = content.board.properties()[property.index()].space;
                self.use_card(actor, card)?;
                events.push(GameEvent::CardEffect {
                    player: actor,
                    code: definition.code.clone(),
                    amount: None,
                });
                self.move_to(actor, to);
                events.push(GameEvent::PlayerMoved {
                    player: actor,
                    from,
                    to,
                });
                self.phase = Phase::AwaitingPurchase { property };
                return Ok(());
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
        let content = Arc::clone(&self.content);
        let definition = content.chance.get(card).ok_or(RuleError::UnknownCard)?;
        let counter_fine = match definition.kind {
            CardKind::Defense(DefenseEffect::BlockSabotage) => None,
            CardKind::Defense(DefenseEffect::CounterSabotage { fine }) => Some(fine),
            _ => return Err(RuleError::NotADefense.into()),
        };
        self.use_card(actor, card)?;
        self.attack = None;
        events.push(GameEvent::AttackBlocked { by: actor });
        if let (Some(position), Some(victim)) = (attack.arrested_at, attack.target_player)
            && self.player(victim)?.jailed.is_some()
        {
            self.release(victim, None, ReleaseReason::Blocked, events)?;
            self.move_to(victim, position);
        }
        if let Some(fine) = counter_fine {
            events.push(GameEvent::CardEffect {
                player: actor,
                code: definition.code.clone(),
                amount: Some(fine),
            });
            self.charge(attack.by, Debt::to(Some(actor), fine));
            self.proceed(self.phase, events)?;
        }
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
        // The target may have left the match meanwhile. The table still has to know it is over.
        if self.land_attack(attack, events).is_err() {
            events.push(GameEvent::AttackFailed { by: attack.by });
        }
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
        if effect.targets_player() {
            let victim = attack.target_player.ok_or(RuleError::InvalidTarget)?;
            if attack.arrested_at.is_none() {
                self.check_player_sabotage(attack.by, victim, effect)?;
            }
            events.push(GameEvent::AttackLanded {
                code: card.code.clone(),
                target_property: None,
                target_player: Some(victim),
            });
            return match effect {
                // Already inside since the card was played.
                SabotageEffect::SendToJail => Ok(()),
                SabotageEffect::StealCard => {
                    let available: Vec<CardId> = self
                        .player(victim)?
                        .hand
                        .iter()
                        .copied()
                        .filter(|&id| !self.is_card_promised(id))
                        .collect();
                    if let Some(&stolen) = self.pick_random(&available) {
                        self.player_mut(victim)?.hand.retain(|&id| id != stolen);
                        let limit = usize::from(content.rules.hand_limit);
                        if self.player(attack.by)?.hand.len() < limit {
                            self.player_mut(attack.by)?.hand.push(stolen);
                        } else {
                            self.deck.discard(stolen);
                        }
                    }
                    Ok(())
                }
                SabotageEffect::DrainCash { amount } => {
                    events.push(GameEvent::CardEffect {
                        player: victim,
                        code: card.code.clone(),
                        amount: Some(amount),
                    });
                    self.demand(victim, Debt::to(Some(attack.by), amount), events)
                }
                SabotageEffect::PushBack { steps } => {
                    let spaces = content.board.spaces.len();
                    let from = self.player(victim)?.position;
                    let to = (from + spaces - usize::from(steps) % spaces) % spaces;
                    self.move_to(victim, to);
                    events.push(GameEvent::PlayerMoved {
                        player: victim,
                        from,
                        to,
                    });
                    Ok(())
                }
                SabotageEffect::Street(_) | SabotageEffect::FinePerLevel { .. } => Ok(()),
            };
        }
        let property = attack.property.ok_or(RuleError::InvalidTarget)?;
        self.check_sabotage(attack.by, property, effect)?;
        let title = self.title(property)?;
        let victim = title.owner.ok_or(RuleError::InvalidTarget)?;
        let levels = title.building.map_or(0, |building| building.level);
        events.push(GameEvent::AttackLanded {
            code: card.code.clone(),
            target_property: Some(property),
            target_player: Some(victim),
        });
        match effect {
            SabotageEffect::Street(effect) => {
                self.mark(property, attack.card, attack.by, effect.rounds)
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
            _ => Ok(()),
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
        let target_player = attack
            .target_player
            .or_else(|| attack.property.and_then(|p| self.title(p).ok()?.owner));
        Some(AttackView {
            by: attack.by,
            code: self.card_view(attack.card)?.code,
            target_property: attack.property,
            target_player,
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

    fn is_card_promised(&self, card: CardId) -> bool {
        let mentions = |terms: &Terms| {
            terms.gives.cards.contains(&card) || terms.receives.cards.contains(&card)
        };
        let in_negotiations = self
            .negotiations
            .iter()
            .flat_map(|item| item.offers())
            .any(|offer| mentions(&offer.terms));
        let in_listings = self.listings.iter().any(|listing| mentions(&listing.terms));
        in_negotiations || in_listings
    }

    fn check_player_sabotage(
        &self,
        by: PlayerId,
        victim: PlayerId,
        effect: SabotageEffect,
    ) -> Result<(), RuleError> {
        if victim == by || !self.is_active(victim) {
            return Err(RuleError::InvalidTarget);
        }
        match effect {
            SabotageEffect::SendToJail | SabotageEffect::PushBack { .. } => {
                if self.player(victim)?.jailed.is_some() {
                    return Err(RuleError::InvalidTarget);
                }
            }
            SabotageEffect::StealCard => {
                let has_unpromised = self
                    .player(victim)?
                    .hand
                    .iter()
                    .any(|&id| !self.is_card_promised(id));
                if !has_unpromised {
                    return Err(RuleError::InvalidTarget);
                }
            }
            SabotageEffect::DrainCash { .. } => {}
            SabotageEffect::Street(_) | SabotageEffect::FinePerLevel { .. } => {
                return Err(RuleError::InvalidTarget);
            }
        }
        Ok(())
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
