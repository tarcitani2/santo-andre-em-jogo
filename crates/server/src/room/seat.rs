use std::collections::VecDeque;

use sa_domain::PlayerId;
use sa_protocol::Appearance;

use super::{LinkId, WallMs};

/// Total time the table waits for one player per match, however many drops there are.
pub(super) const PAUSE_BUDGET_MS: u64 = 60_000;
const REMEMBERED_COMMANDS: usize = 64;

pub(super) struct Seat {
    pub id: PlayerId,
    pub name: String,
    pub color: u8,
    pub appearance: Appearance,
    pub ready: bool,
    /// Secret that lets the same person come back. A nickname is not enough.
    pub token: String,
    pub link: Option<LinkId>,
    pub log: CommandLog,
    pub absent_since: Option<WallMs>,
    pub pause_left: u64,
}

impl Seat {
    /// End of the pause this absence may still cause.
    pub fn pause_ends(&self) -> Option<WallMs> {
        self.absent_since.map(|since| since + self.pause_left)
    }

    pub fn mark_absent(&mut self, now: WallMs) {
        self.link = None;
        self.absent_since.get_or_insert(now);
    }

    pub fn mark_present(&mut self, link: LinkId, now: WallMs) {
        self.link = Some(link);
        if let Some(since) = self.absent_since.take() {
            self.pause_left = self.pause_left.saturating_sub(now.saturating_sub(since));
        }
    }
}

pub(super) enum Replay {
    New,
    /// Already processed: this was the result.
    Known(Option<&'static str>),
    /// Too old to remember. It is never executed again.
    Forgotten,
}

/// Remembers recent results so a retransmitted command cannot run twice.
#[derive(Default)]
pub(super) struct CommandLog {
    last_seq: u64,
    recent: VecDeque<(u64, Option<&'static str>)>,
}

impl CommandLog {
    pub const fn last_seq(&self) -> u64 {
        self.last_seq
    }

    pub fn lookup(&self, seq: u64) -> Replay {
        if seq > self.last_seq {
            return Replay::New;
        }
        match self.recent.iter().find(|(known, _)| *known == seq) {
            Some((_, error)) => Replay::Known(*error),
            None => Replay::Forgotten,
        }
    }

    pub fn record(&mut self, seq: u64, error: Option<&'static str>) {
        self.last_seq = seq;
        if self.recent.len() == REMEMBERED_COMMANDS {
            self.recent.pop_front();
        }
        self.recent.push_back((seq, error));
    }
}
