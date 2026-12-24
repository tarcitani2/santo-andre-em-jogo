use crate::RoomError;

const MAX_NAME_CHARS: usize = 16;

/// Trims and validates a display name. Only letters, digits, spaces and `_-.` are allowed,
/// which keeps control characters and text-direction tricks out of every screen and log.
pub fn clean_name(raw: &str) -> Result<String, RoomError> {
    let name = raw.split_whitespace().collect::<Vec<_>>().join(" ");
    let allowed = |c: char| c.is_alphanumeric() || matches!(c, ' ' | '_' | '-' | '.');
    if name.is_empty() || name.chars().count() > MAX_NAME_CHARS || !name.chars().all(allowed) {
        return Err(RoomError::InvalidName);
    }
    Ok(name)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn cleans_and_rejects_names() {
        assert_eq!(clean_name("  João   da Silva "), Ok("João da Silva".into()));
        for bad in ["", "   ", "a\u{202e}b", "[b]x", "12345678901234567"] {
            assert_eq!(clean_name(bad), Err(RoomError::InvalidName), "{bad:?}");
        }
    }
}
