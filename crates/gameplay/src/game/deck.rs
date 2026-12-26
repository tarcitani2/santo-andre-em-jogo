use sa_domain::GameRng;

/// Cards to draw and cards already used, which come back when the first ones run out.
#[derive(Clone, Debug, PartialEq, Eq)]
pub(super) struct Deck<T> {
    waiting: Vec<T>,
    used: Vec<T>,
}

impl<T: Copy> Deck<T> {
    pub fn new(cards: impl IntoIterator<Item = T>, rng: &mut GameRng) -> Self {
        let mut waiting: Vec<T> = cards.into_iter().collect();
        rng.shuffle(&mut waiting);
        Self {
            waiting,
            used: Vec::new(),
        }
    }

    /// Nothing only when every card is in somebody's hand.
    pub fn draw(&mut self, rng: &mut GameRng) -> Option<T> {
        if self.waiting.is_empty() {
            self.waiting.append(&mut self.used);
            rng.shuffle(&mut self.waiting);
        }
        self.waiting.pop()
    }

    /// One of those that pass the test, wherever they are in the deck. The rest stays in order.
    pub fn draw_where(&mut self, rng: &mut GameRng, is_wanted: impl Fn(T) -> bool) -> Option<T>
    where
        T: PartialEq,
    {
        let mut found: Vec<T> = self.iter().filter(|&card| is_wanted(card)).collect();
        rng.shuffle(&mut found);
        let card = found.pop()?;
        self.take(card);
        Some(card)
    }

    pub fn discard(&mut self, card: T) {
        self.used.push(card);
    }

    pub fn iter(&self) -> impl Iterator<Item = T> {
        self.waiting.iter().chain(&self.used).copied()
    }
}

impl<T: Copy + PartialEq> Deck<T> {
    /// Leaves the deck, as if somebody had drawn it.
    pub fn take(&mut self, card: T) {
        self.waiting.retain(|&it| it != card);
        self.used.retain(|&it| it != card);
    }

    /// For arranged tables: tests and the developer mode.
    pub fn put_on_top(&mut self, card: T) {
        self.take(card);
        self.waiting.push(card);
    }
}
