//! Removing someone who has been away for too long.

use std::collections::{BTreeMap, BTreeSet};

use sa_domain::PlayerId;
use sa_protocol::{RemovalVoteView, RoomError, SkipVoteView};

use super::{Room, WallMs};

/// How long somebody may be away before the table can vote, or before the autopilot gives up
/// on a debt it cannot pay. Counted since the drop.
pub(super) const LONG_ABSENCE_MS: u64 = 5 * 60_000;

/// How long somebody may think, in match time, before the table can move on.
pub(super) const LONG_DECISION_MS: u64 = 3 * 60_000;

/// Who wants each absent player out.
pub(super) type RemovalVotes = BTreeMap<PlayerId, BTreeSet<PlayerId>>;

impl Room {
    pub(super) fn vote_skip(
        &mut self,
        me: PlayerId,
        skip: bool,
        now: WallMs,
    ) -> Result<(), RoomError> {
        let slow = self.slow_player(now).ok_or(RoomError::VoteTooEarly)?;
        if me == slow || !self.is_playing(me) {
            return Err(RoomError::CannotVote);
        }
        if let Some(play) = self.play.as_mut() {
            if skip {
                play.skip_votes.insert(me);
            } else {
                play.skip_votes.remove(&me);
            }
        }
        if !self.settle_skip(now) {
            self.announce_room(now);
        }
        Ok(())
    }

    /// Moves on when most of the others agree. Returns whether it did.
    pub(super) fn settle_skip(&mut self, now: WallMs) -> bool {
        let agreed = self
            .skip_view(now)
            .is_some_and(|vote| vote.voted.len() >= usize::from(vote.needed));
        agreed && self.skip_slow_player(now)
    }

    pub(super) fn skip_view(&self, now: WallMs) -> Option<SkipVoteView> {
        let player = self.slow_player(now)?;
        let voters: Vec<PlayerId> = self
            .seats
            .iter()
            .filter(|seat| seat.link.is_some() && seat.id != player && self.is_playing(seat.id))
            .map(|seat| seat.id)
            .collect();
        let votes = &self.play.as_ref()?.skip_votes;
        if voters.is_empty() {
            return None;
        }
        Some(SkipVoteView {
            player,
            voted: voters
                .iter()
                .copied()
                .filter(|id| votes.contains(id))
                .collect(),
            needed: u8::try_from(voters.len() / 2 + 1).unwrap_or(u8::MAX),
        })
    }

    pub(super) fn vote_removal(
        &mut self,
        me: PlayerId,
        target: PlayerId,
        remove: bool,
        now: WallMs,
    ) -> Result<(), RoomError> {
        if !self.is_playing(target) {
            return Err(RoomError::CannotVote);
        }
        let since = self.absent_since(target).ok_or(RoomError::CannotVote)?;
        if now < since + LONG_ABSENCE_MS {
            return Err(RoomError::VoteTooEarly);
        }
        let votes = self.votes.entry(target).or_default();
        if remove {
            votes.insert(me);
        } else {
            votes.remove(&me);
        }
        self.settle_votes(now);
        self.announce_room(now);
        Ok(())
    }

    /// Removes everyone that most of the connected people want out.
    pub(super) fn settle_votes(&mut self, now: WallMs) {
        let needed = self.votes_needed();
        let decided: Vec<PlayerId> = self
            .votes
            .keys()
            .copied()
            .filter(|&target| self.count_votes(target) >= needed)
            .collect();
        for target in decided {
            self.votes.remove(&target);
            self.remove_from_match(target, now);
        }
    }

    /// One entry for each player that can be voted out now.
    pub(super) fn vote_views(&self, now: WallMs) -> Vec<RemovalVoteView> {
        self.seats
            .iter()
            .filter(|seat| self.is_playing(seat.id))
            .filter(|seat| {
                let since = seat.absent_since;
                since.is_some_and(|since| now >= since + LONG_ABSENCE_MS)
            })
            .map(|seat| RemovalVoteView {
                player: seat.id,
                votes: self.count_votes(seat.id),
                needed: self.votes_needed(),
            })
            .collect()
    }

    /// Only votes of people who are here count.
    fn count_votes(&self, target: PlayerId) -> u8 {
        let votes = self.votes.get(&target);
        let here = self.seats.iter().filter(|seat| {
            seat.link.is_some() && votes.is_some_and(|votes| votes.contains(&seat.id))
        });
        u8::try_from(here.count()).unwrap_or(u8::MAX)
    }

    fn votes_needed(&self) -> u8 {
        let connected = self.seats.iter().filter(|seat| seat.link.is_some());
        u8::try_from(connected.count() / 2 + 1).unwrap_or(u8::MAX)
    }
}
