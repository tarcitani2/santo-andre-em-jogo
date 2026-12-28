//! Seats, passwords and readiness.

use sa_domain::PlayerId;
use sa_gameplay::{Goals, RuleError};
use sa_protocol::{CHARACTER_COUNT, RoomError, clean_name};

use super::seat::{CommandLog, PAUSE_BUDGET_MS, Seat};
use super::{LinkId, Output, Room, WallMs};

/// What a person asks for when joining.
pub(super) struct Newcomer {
    pub name: String,
    pub password: Option<String>,
    pub host_token: Option<String>,
    pub character: Option<u8>,
}

impl Room {
    pub(super) fn join(
        &mut self,
        link: LinkId,
        newcomer: &Newcomer,
    ) -> Result<PlayerId, RoomError> {
        let host_token = newcomer.host_token.as_deref();
        // The host typed the password moments ago, so the token already proves enough.
        let has_token = self.is_managed() && self.config.host_token.as_deref() == host_token;
        // Without a token, whoever arrives first hosts, but still needs the password.
        let is_host = has_token || (!self.is_managed() && self.host.is_none());
        if !has_token
            && self
                .config
                .password
                .as_deref()
                .is_some_and(|it| newcomer.password.as_deref() != Some(it))
        {
            return Err(RoomError::WrongPassword);
        }
        let name = clean_name(&newcomer.name)?;
        if self.seats.len() >= usize::from(self.config.max_players) {
            return Err(RoomError::RoomFull);
        }
        if self
            .seats
            .iter()
            .any(|seat| seat.name.to_lowercase() == name.to_lowercase())
        {
            return Err(RoomError::NameTaken);
        }
        let id = (0..self.config.max_players)
            .map(PlayerId)
            .find(|&id| self.seats.iter().all(|seat| seat.id != id) && !self.has_played(id))
            .ok_or(RoomError::RoomFull)?;
        let character = newcomer
            .character
            .into_iter()
            .chain(0..CHARACTER_COUNT)
            .find(|&character| self.is_character_free(character))
            .ok_or(RoomError::RoomFull)?;
        let token = self.new_token();
        self.seats.push(Seat {
            id,
            name,
            character,
            ready: false,
            token,
            link: Some(link),
            log: CommandLog::default(),
            absent_since: None,
            pause_left: PAUSE_BUDGET_MS,
        });
        self.seats.sort_by_key(|seat| seat.id);
        if is_host {
            self.host = Some(id);
        }
        Ok(id)
    }

    pub(super) fn resume(
        &mut self,
        link: LinkId,
        token: &str,
        now: WallMs,
    ) -> Result<PlayerId, RoomError> {
        let index = self
            .seats
            .iter()
            .position(|seat| seat.token == token)
            .ok_or(RoomError::UnknownSession)?;
        self.forgive_outage(now);
        let seat = &mut self.seats[index];
        let previous = seat.link;
        seat.mark_present(link, now);
        let id = seat.id;
        self.votes.remove(&id);
        if let Some(previous) = previous {
            self.output
                .push_back(Output::Hangup(previous, Some(RoomError::SessionReplaced)));
        }
        Ok(id)
    }

    pub(super) fn set_ready(
        &mut self,
        me: PlayerId,
        ready: bool,
        now: WallMs,
    ) -> Result<(), RoomError> {
        self.check_lobby()?;
        if let Some(seat) = self.seat_mut(me) {
            seat.ready = ready;
        }
        self.announce_room(now);
        Ok(())
    }

    pub(super) fn set_character(
        &mut self,
        me: PlayerId,
        character: u8,
        now: WallMs,
    ) -> Result<(), RoomError> {
        self.check_lobby()?;
        let is_mine = self
            .seats
            .iter()
            .any(|it| it.id == me && it.character == character);
        if !is_mine && !self.is_character_free(character) {
            return Err(RoomError::CharacterUnavailable);
        }
        if let Some(seat) = self.seat_mut(me) {
            seat.character = character;
        }
        self.announce_room(now);
        Ok(())
    }

    fn is_character_free(&self, character: u8) -> bool {
        character < CHARACTER_COUNT && self.seats.iter().all(|seat| seat.character != character)
    }

    /// Everyone agreed to play for the previous goals, so changing them asks again.
    pub(super) fn set_goals(
        &mut self,
        me: PlayerId,
        goals: Goals,
        now: WallMs,
    ) -> Result<(), &'static str> {
        self.check_host(me).map_err(RoomError::code)?;
        self.check_lobby().map_err(RoomError::code)?;
        goals.check(&self.content).map_err(RuleError::code)?;
        if goals != self.goals {
            self.goals = goals;
            for seat in &mut self.seats {
                seat.ready = false;
            }
        }
        self.announce_room(now);
        Ok(())
    }

    /// While nobody was connected the network was down, not the players. That time does not
    /// count against anyone, or the first to return would find the others already punished.
    fn forgive_outage(&mut self, now: WallMs) {
        if self.seats.iter().any(|seat| seat.link.is_some()) {
            return;
        }
        let Some(started) = self.seats.iter().filter_map(|seat| seat.absent_since).max() else {
            return;
        };
        for since in self
            .seats
            .iter_mut()
            .filter_map(|seat| seat.absent_since.as_mut())
        {
            *since += now.saturating_sub(started);
        }
    }

    /// Explicit exit. Nobody waits for who will not come back.
    pub(super) fn leave(&mut self, me: PlayerId, now: WallMs) {
        self.take_out(me, None, now);
    }

    pub(super) fn kick(
        &mut self,
        me: PlayerId,
        target: PlayerId,
        now: WallMs,
    ) -> Result<(), RoomError> {
        self.check_host(me)?;
        if target == me || self.seat_mut(target).is_none() {
            return Err(RoomError::CannotKick);
        }
        tracing::info!(player = target.0, "kicked by the host");
        self.output.push_back(Output::Expelled(target));
        self.take_out(target, Some(RoomError::Kicked), now);
        Ok(())
    }

    /// Ends the pause that whoever dropped is causing. The autopilot plays for them.
    pub(super) fn go_on(&mut self, me: PlayerId, now: WallMs) -> Result<(), RoomError> {
        self.check_host(me)?;
        for seat in &mut self.seats {
            if seat.absent_since.is_some() {
                seat.pause_left = 0;
            }
        }
        self.refresh_pause(now);
        self.announce_room(now);
        Ok(())
    }

    /// Frees the seat. In a match the number stays taken until the end, because the others still
    /// read about it, but the old session no longer opens it.
    fn take_out(&mut self, target: PlayerId, reason: Option<RoomError>, now: WallMs) {
        if let Some(link) = self.seat_mut(target).and_then(|seat| seat.link) {
            self.output.push_back(Output::Hangup(link, reason));
        }
        if self.play.is_none() {
            self.remove_seat(target);
        } else {
            let token = self.new_token();
            if let Some(seat) = self.seat_mut(target) {
                seat.token = token;
                seat.mark_absent(now);
                seat.pause_left = 0;
            }
            if self.is_playing(target) {
                self.remove_from_match(target, now);
            }
        }
        self.refresh_pause(now);
        // With fewer people here, the votes already given may be enough.
        self.settle_votes(now);
        self.announce_room(now);
    }

    fn new_token(&mut self) -> String {
        format!("{:016x}{:016x}", (self.entropy)(), (self.entropy)())
    }

    /// A lost connection. The owner of a managed room keeps the seat even in the lobby,
    /// because the room only exists while that person's game is open.
    pub(super) fn drop_link(&mut self, me: PlayerId, now: WallMs) {
        let keeps_seat = self.play.is_some() || self.owns_room(me);
        self.vacate(me, keeps_seat, now);
    }

    fn vacate(&mut self, me: PlayerId, keep_seat: bool, now: WallMs) {
        if !keep_seat {
            self.remove_seat(me);
        } else if let Some(seat) = self.seat_mut(me) {
            seat.mark_absent(now);
        }
        self.refresh_pause(now);
        // With fewer people here, the votes already given may be enough.
        self.settle_votes(now);
        self.announce_room(now);
    }

    pub(super) fn close_room(&mut self, me: PlayerId) -> Result<(), RoomError> {
        self.check_host(me)?;
        self.output.push_back(Output::Shutdown);
        Ok(())
    }

    /// Managed rooms live inside the host's game, which closes them when it exits.
    pub(super) fn is_managed(&self) -> bool {
        self.config.host_token.is_some()
    }

    pub(super) fn owns_room(&self, me: PlayerId) -> bool {
        self.is_managed() && self.host == Some(me)
    }

    pub(super) fn check_host(&self, me: PlayerId) -> Result<(), RoomError> {
        if self.host == Some(me) {
            Ok(())
        } else {
            Err(RoomError::HostOnly)
        }
    }

    pub(super) fn check_lobby(&self) -> Result<(), RoomError> {
        if self.play.is_none() {
            Ok(())
        } else {
            Err(RoomError::MatchInProgress)
        }
    }

    pub(super) fn remove_seat(&mut self, me: PlayerId) {
        self.seats.retain(|seat| seat.id != me);
        if self.host == Some(me) {
            // A managed room belongs to whoever holds the token. Others pass it on.
            let heir = self.seats.first().map(|seat| seat.id);
            self.host = heir.filter(|_| !self.is_managed());
        }
    }
}
