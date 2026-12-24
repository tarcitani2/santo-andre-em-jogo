/// Result of one roll of two dice.
pub type Dice = [u8; 2];

/// SplitMix64. Small, portable and stable, so a seed always replays the same match.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct GameRng {
    state: u64,
}

impl GameRng {
    #[must_use]
    pub const fn from_seed(seed: u64) -> Self {
        Self { state: seed }
    }

    pub const fn next_u64(&mut self) -> u64 {
        self.state = self.state.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut z = self.state;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        z ^ (z >> 31)
    }

    /// Uniform value in `0..bound`. Rejects the biased tail instead of folding it.
    pub const fn below(&mut self, bound: u64) -> u64 {
        assert!(bound > 0);
        let limit = u64::MAX - u64::MAX % bound;
        loop {
            let value = self.next_u64();
            if value < limit {
                return value % bound;
            }
        }
    }

    /// Fisher-Yates.
    pub fn shuffle<T>(&mut self, items: &mut [T]) {
        for last in (1..items.len()).rev() {
            let chosen = self.below(last as u64 + 1) as usize;
            items.swap(last, chosen);
        }
    }

    pub const fn roll(&mut self) -> Dice {
        [self.die(), self.die()]
    }

    const fn die(&mut self) -> u8 {
        self.below(6) as u8 + 1
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn same_seed_replays_the_same_rolls() {
        let mut a = GameRng::from_seed(42);
        let mut b = GameRng::from_seed(42);
        for _ in 0..1_000 {
            assert_eq!(a.roll(), b.roll());
        }
    }

    #[test]
    fn shuffling_keeps_every_item_and_is_even() {
        let mut rng = GameRng::from_seed(3);
        let mut firsts = [0u32; 5];
        for _ in 0..5_000 {
            let mut items = [0, 1, 2, 3, 4];
            rng.shuffle(&mut items);
            firsts[items[0]] += 1;
            items.sort_unstable();
            assert_eq!(items, [0, 1, 2, 3, 4]);
        }
        assert!(
            firsts.iter().all(|&n| (850..1_150).contains(&n)),
            "{firsts:?}"
        );
        rng.shuffle::<u8>(&mut []);
    }

    #[test]
    fn dice_cover_all_faces_evenly() {
        let mut rng = GameRng::from_seed(7);
        let mut faces = [0u32; 7];
        for _ in 0..60_000 {
            for die in rng.roll() {
                faces[usize::from(die)] += 1;
            }
        }
        assert_eq!(faces[0], 0);
        assert!(
            faces[1..].iter().all(|&n| (19_000..21_000).contains(&n)),
            "{faces:?}"
        );
    }
}
