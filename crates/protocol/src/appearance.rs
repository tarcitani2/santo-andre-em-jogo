use serde::{Deserialize, Serialize};

/// How a character looks. Each number picks one of the options that the client draws.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Appearance {
    pub skin: u8,
    pub face: u8,
    pub hair: u8,
    pub hair_color: u8,
    pub beard: u8,
    pub outfit: u8,
    pub shoes: u8,
    pub accessory: u8,
    /// How the character reacts to what happens.
    pub temper: u8,
}

/// How many options each part has.
pub const APPEARANCE_OPTIONS: Appearance = Appearance {
    skin: 8,
    face: 5,
    hair: 10,
    hair_color: 8,
    beard: 5,
    outfit: 6,
    shoes: 4,
    accessory: 9,
    temper: 4,
};

impl Appearance {
    #[must_use]
    pub fn is_valid(&self) -> bool {
        self.parts()
            .into_iter()
            .zip(APPEARANCE_OPTIONS.parts())
            .all(|(chosen, options)| chosen < options)
    }

    const fn parts(&self) -> [u8; 9] {
        [
            self.skin,
            self.face,
            self.hair,
            self.hair_color,
            self.beard,
            self.outfit,
            self.shoes,
            self.accessory,
            self.temper,
        ]
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_part_has_its_own_limit() {
        assert!(Appearance::default().is_valid());
        assert!(!APPEARANCE_OPTIONS.is_valid());
        let last = Appearance {
            skin: 7,
            face: 4,
            hair: 9,
            hair_color: 7,
            beard: 4,
            outfit: 5,
            shoes: 3,
            accessory: 8,
            temper: 3,
        };
        assert!(last.is_valid());
        let wrong = [
            Appearance { skin: 8, ..last },
            Appearance { temper: 4, ..last },
            Appearance { shoes: 255, ..last },
        ];
        assert!(wrong.iter().all(|it| !it.is_valid()));
    }
}
