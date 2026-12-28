//! What a stranger may do before the room knows who it is, and how often. The network layer asks
//! here first, so that guessing passwords is slow and nobody can keep the others outside.

use std::collections::{BTreeMap, HashMap};
use std::net::{IpAddr, Ipv6Addr};
use std::sync::{Arc, Mutex, PoisonError};

use sa_domain::PlayerId;
use sa_protocol::{Entry, RoomError};

use crate::room::{Room, WallMs};

/// Wrong passwords accepted in a row. After that, one more each [`WRONG_PASSWORD_MS`].
const WRONG_PASSWORDS: u64 = 5;
const WRONG_PASSWORD_MS: u64 = 30_000;
/// How long somebody the host took out stays outside, whatever the new name.
const EXPELLED_MS: u64 = 10 * 60_000;
/// Every seat taken during a match stays taken until its end, even when the person leaves.
const ABANDONED_SEATS: usize = 2;
/// Networks of this many leading segments of IPv6 count as one: they belong to one customer.
const IPV6_SEGMENTS: usize = 3;

/// Where a connection comes from. Kept in memory only and never written to a log.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum Source {
    /// The computer of the host.
    Own,
    Address(IpAddr),
}

impl Source {
    /// Through the internet link everybody arrives from the tunnel, which runs on this computer
    /// and tells the real address. Nobody else is believed when saying it.
    #[must_use]
    pub fn of(peer: IpAddr, local: IpAddr, forwarded: Option<&str>) -> Self {
        let peer = peer.to_canonical();
        if !peer.is_loopback() && peer != local.to_canonical() {
            return Self::Address(network_of(peer));
        }
        forwarded
            .and_then(|text| text.trim().parse::<IpAddr>().ok())
            .map_or(Self::Own, |it| Self::Address(network_of(it.to_canonical())))
    }
}

fn network_of(address: IpAddr) -> IpAddr {
    match address {
        IpAddr::V4(_) => address,
        IpAddr::V6(address) => {
            let mut segments = address.segments();
            segments[IPV6_SEGMENTS..].fill(0);
            IpAddr::V6(Ipv6Addr::from(segments))
        }
    }
}

/// Limits how many connections wait at the same time, in all and from each source.
#[derive(Debug)]
pub struct Queue {
    most: usize,
    most_each: usize,
    waiting: Mutex<HashMap<Source, usize>>,
}

/// A place in a [`Queue`], given back when dropped.
#[derive(Debug)]
pub struct Ticket {
    queue: Arc<Queue>,
    source: Source,
}

impl Queue {
    #[must_use]
    pub fn new(most: usize, most_each: usize) -> Arc<Self> {
        Arc::new(Self {
            most,
            most_each,
            waiting: Mutex::default(),
        })
    }

    /// Nothing when there is no place. The own computer only respects the total, because the
    /// tunnel brings many people from there.
    #[must_use]
    pub fn enter(self: &Arc<Self>, source: Source) -> Option<Ticket> {
        let mut waiting = self.waiting.lock().unwrap_or_else(PoisonError::into_inner);
        let mine = waiting.get(&source).copied().unwrap_or(0);
        let is_crowding = source != Source::Own && mine >= self.most_each;
        if is_crowding || waiting.values().sum::<usize>() >= self.most {
            return None;
        }
        waiting.insert(source, mine + 1);
        Some(Ticket {
            queue: Arc::clone(self),
            source,
        })
    }
}

impl Drop for Ticket {
    fn drop(&mut self) {
        let mut waiting = self
            .queue
            .waiting
            .lock()
            .unwrap_or_else(PoisonError::into_inner);
        if let Some(count) = waiting.get_mut(&self.source) {
            *count -= 1;
            if *count == 0 {
                waiting.remove(&self.source);
            }
        }
    }
}

/// A connection that may still be anybody. It holds a place in the queue until it gets a seat or
/// ends, so whoever plays never disputes places with strangers.
#[derive(Debug)]
pub struct Guest {
    pub source: Source,
    ticket: Mutex<Option<Ticket>>,
}

impl Guest {
    #[must_use]
    pub fn arrive(queue: &Arc<Queue>, source: Source) -> Option<Arc<Self>> {
        let ticket = Mutex::new(Some(queue.enter(source)?));
        Some(Arc::new(Self { source, ticket }))
    }

    pub fn sit_down(&self) {
        self.ticket
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .take();
    }
}

/// Remembers who has been abusing this room.
#[derive(Debug, Default)]
pub struct Door {
    /// Until when the wrong passwords of each source weigh on it.
    strikes: HashMap<Source, WallMs>,
    sweep_at: WallMs,
    expelled: HashMap<Source, WallMs>,
    /// Where each person last came from.
    people: BTreeMap<PlayerId, Source>,
    /// Who got a seat during this match.
    latecomers: Vec<(Source, PlayerId)>,
}

impl Door {
    /// Asks the room for a seat, unless this source has to wait.
    pub fn enter(
        &mut self,
        room: &mut Room,
        guest: &Guest,
        link: crate::room::LinkId,
        entry: Entry,
        now: WallMs,
    ) -> Result<PlayerId, RoomError> {
        let source = guest.source;
        // Whoever comes back proves it with a secret that cannot be guessed.
        let is_new = matches!(entry, Entry::Join { .. });
        if is_new {
            self.check(room, source, now)?;
        }
        let in_match = room.is_in_match();
        let result = room.enter(link, entry, now);
        match result {
            Ok(player) => {
                guest.sit_down();
                self.people.insert(player, source);
                if is_new && in_match {
                    self.latecomers.push((source, player));
                }
            }
            Err(RoomError::WrongPassword) => self.strike(source, now),
            Err(_) => {}
        }
        result
    }

    /// The host took this person out.
    pub fn expel(&mut self, player: PlayerId, now: WallMs) {
        match self.people.get(&player) {
            None | Some(Source::Own) => {}
            Some(&source) => {
                self.expelled.insert(source, now + EXPELLED_MS);
            }
        }
    }

    /// Seats are free again once the match is over.
    pub fn follow(&mut self, room: &Room) {
        if !room.is_in_match() {
            self.latecomers.clear();
        }
    }

    /// Before looking at the password, or the answer would still tell whether it is right.
    fn check(&self, room: &Room, source: Source, now: WallMs) -> Result<(), RoomError> {
        let weight = self.strikes.get(&source).copied().unwrap_or(0);
        if weight > now + WRONG_PASSWORD_MS * (WRONG_PASSWORDS - 1) {
            return Err(RoomError::TooManyAttempts);
        }
        if self.expelled.get(&source).is_some_and(|&until| until > now) {
            return Err(RoomError::Kicked);
        }
        let abandoned = self
            .latecomers
            .iter()
            .filter(|(from, player)| *from == source && !room.is_here(*player));
        if source != Source::Own && abandoned.count() >= ABANDONED_SEATS {
            return Err(RoomError::MatchInProgress);
        }
        Ok(())
    }

    fn strike(&mut self, source: Source, now: WallMs) {
        if now >= self.sweep_at {
            self.strikes.retain(|_, until| *until > now);
            self.sweep_at = now + WRONG_PASSWORD_MS;
        }
        let until = self.strikes.entry(source).or_default();
        *until = now.max(*until) + WRONG_PASSWORD_MS;
    }
}

#[cfg(test)]
#[allow(clippy::expect_used, clippy::unwrap_used)]
mod tests {
    use sa_gameplay::Content;
    use sa_protocol::RoomCommand;

    use super::*;
    use crate::config::ServerConfig;
    use crate::room::{LinkId, Output};

    const HOST: &str = "192.168.0.10";
    const PASSWORD: &str = "capivara";

    fn address(text: &str) -> IpAddr {
        text.parse().unwrap()
    }

    fn from(text: &str) -> Source {
        Source::of(address(text), address(HOST), None)
    }

    struct Lab {
        room: Room,
        door: Door,
        queue: Arc<Queue>,
        links: u64,
        now: WallMs,
    }

    impl Lab {
        fn new() -> Self {
            let config = ServerConfig {
                password: Some(PASSWORD.into()),
                host_token: Some("dono".into()),
                ..ServerConfig::default()
            };
            let mut seed = 0;
            let entropy = Box::new(move || {
                seed += 1;
                seed
            });
            let mut lab = Self {
                room: Room::new(config, Content::embedded().unwrap(), entropy),
                door: Door::default(),
                queue: Queue::new(64, 8),
                links: 0,
                now: 1_000,
            };
            lab.try_entry(Source::Own, "Dono", None, Some("dono"))
                .unwrap();
            lab
        }

        fn try_entry(
            &mut self,
            source: Source,
            name: &str,
            password: Option<&str>,
            host_token: Option<&str>,
        ) -> Result<PlayerId, RoomError> {
            self.links += 1;
            let guest = Guest::arrive(&self.queue, source).unwrap();
            let entry = Entry::Join {
                name: name.into(),
                password: password.map(str::to_owned),
                host_token: host_token.map(str::to_owned),
                character: None,
            };
            let link = LinkId(self.links);
            self.door.follow(&self.room);
            self.door
                .enter(&mut self.room, &guest, link, entry, self.now)
        }

        fn join(&mut self, source: Source, name: &str) -> Result<PlayerId, RoomError> {
            self.try_entry(source, name, Some(PASSWORD), None)
        }

        fn command(&mut self, link: u64, seq: u64, command: RoomCommand) {
            self.door.follow(&self.room);
            self.room.command(LinkId(link), seq, command, self.now);
            while let Some(output) = self.room.next_output() {
                if let Output::Expelled(player) = output {
                    self.door.expel(player, self.now);
                }
            }
        }
    }

    #[test]
    fn only_the_tunnel_of_this_computer_tells_the_real_address() {
        let host = address(HOST);
        let guest = Source::Address(address("203.0.113.9"));
        for own in ["127.0.0.1", HOST, "::ffff:127.0.0.1"] {
            assert_eq!(Source::of(address(own), host, None), Source::Own);
            assert_eq!(Source::of(address(own), host, Some("203.0.113.9")), guest);
        }
        // Somebody of the network who pretends to be another one.
        let liar = Source::of(address("192.168.0.77"), host, Some("203.0.113.9"));
        assert_eq!(liar, from("192.168.0.77"));
        assert_eq!(
            from("2001:db8:1:2::3"),
            from("2001:db8:1:ffff::9"),
            "one customer has many addresses"
        );
        assert_ne!(from("2001:db8:1::3"), from("2001:db8:2::3"));
    }

    #[test]
    fn guessing_the_password_is_slow_and_only_the_guesser_waits() {
        let mut lab = Lab::new();
        let (guesser, friend) = (from("203.0.113.9"), from("203.0.113.10"));
        for _ in 0..WRONG_PASSWORDS {
            let result = lab.try_entry(guesser, "Eva", Some("0000"), None);
            assert_eq!(result, Err(RoomError::WrongPassword));
        }
        // Not even the right one, or the answer would confirm it.
        assert_eq!(lab.join(guesser, "Eva"), Err(RoomError::TooManyAttempts));
        let pretending = lab.try_entry(guesser, "Eva", Some(PASSWORD), Some("chute"));
        assert_eq!(pretending, Err(RoomError::TooManyAttempts));
        assert!(lab.join(friend, "Ana").is_ok());

        // In a whole hour, a guess each half minute.
        let mut guesses = 0;
        for _ in 0..3_600 {
            lab.now += 1_000;
            let result = lab.try_entry(guesser, "Eva", Some("0000"), None);
            guesses += u32::from(result == Err(RoomError::WrongPassword));
        }
        assert!((115..=125).contains(&guesses), "{guesses} guesses");
        lab.now += WRONG_PASSWORD_MS;
        assert!(lab.join(guesser, "Eva").is_ok(), "only had to wait");
    }

    #[test]
    fn whoever_was_expelled_waits_outside_with_any_name() {
        let mut lab = Lab::new();
        let source = from("203.0.113.9");
        let player = lab.join(source, "Eva").unwrap();
        lab.command(1, 1, RoomCommand::Kick { player });
        assert_eq!(lab.join(source, "Outra"), Err(RoomError::Kicked));
        assert!(lab.join(from("203.0.113.10"), "Ana").is_ok());
        lab.now += EXPELLED_MS;
        assert!(lab.join(source, "Outra").is_ok());
    }

    #[test]
    fn nobody_uses_up_the_seats_of_a_match() {
        let mut lab = Lab::new();
        lab.join(from("203.0.113.10"), "Ana").unwrap();
        lab.command(2, 1, RoomCommand::SetReady { ready: true });
        lab.command(1, 1, RoomCommand::StartMatch);
        assert!(lab.room.is_in_match());

        let source = from("203.0.113.9");
        for turn in 0..ABANDONED_SEATS {
            lab.join(source, &format!("Eva {turn}")).unwrap();
            lab.command(lab.links, 1, RoomCommand::Leave);
        }
        assert_eq!(lab.join(source, "Eva"), Err(RoomError::MatchInProgress));
        // Many people of the same house may still arrive together, as long as they stay.
        let house = from("203.0.113.11");
        for name in ["Rui", "Lia", "Bia"] {
            assert!(lab.join(house, name).is_ok(), "{name}");
        }
    }

    #[test]
    fn a_queue_has_places_for_the_others() {
        let queue = Queue::new(5, 2);
        let (one, other) = (from("203.0.113.9"), from("203.0.113.10"));
        let mine: Vec<_> = (0..2).map(|_| queue.enter(one).unwrap()).collect();
        assert!(queue.enter(one).is_none());
        let guest = Guest::arrive(&queue, other).unwrap();
        let own: Vec<_> = (0..2).map(|_| queue.enter(Source::Own).unwrap()).collect();
        assert!(queue.enter(Source::Own).is_none(), "the total counts");
        guest.sit_down();
        assert!(queue.enter(Source::Own).is_some());
        drop((mine, own));
        assert!(queue.enter(one).is_some());
    }
}
