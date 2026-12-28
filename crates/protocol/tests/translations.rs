//! The client must explain, in Portuguese, every code that this build can produce.

use std::collections::BTreeSet;

use sa_protocol::{CHARACTER_COUNT, all_error_codes};

const MESSAGES: &str = include_str!("../../../client/scripts/text/messages.gd");
const WEB_MESSAGES: &str = include_str!("../../../web/data/messages.json");
const WEB_CAST: &str = include_str!("../../../web/data/cast.json");

#[test]
fn every_error_code_has_a_translation() {
    let missing: Vec<_> = all_error_codes()
        .filter(|code| !MESSAGES.contains(&format!("\"{code}\":")))
        .collect();
    assert!(missing.is_empty(), "add to messages.gd: {missing:?}");
}

#[test]
fn web_catalog_covers_all_error_codes_and_characters() {
    let messages: serde_json::Value =
        serde_json::from_str(WEB_MESSAGES).expect("web/data/messages.json must be valid JSON");
    let map = messages
        .as_object()
        .expect("web/data/messages.json must be an object");
    let missing: Vec<_> = all_error_codes()
        .filter(|code| {
            !map.get(*code)
                .and_then(|v| v.as_str())
                .is_some_and(|s| !s.is_empty())
        })
        .collect();
    assert!(
        missing.is_empty(),
        "missing in web/data/messages.json: {missing:?}"
    );

    let cast: serde_json::Value =
        serde_json::from_str(WEB_CAST).expect("web/data/cast.json must be valid JSON");
    let people = cast["people"]
        .as_array()
        .expect("web/data/cast.json people must be an array");
    assert_eq!(people.len(), usize::from(CHARACTER_COUNT));
    let mut slugs = BTreeSet::new();
    for (index, person) in people.iter().enumerate() {
        assert_eq!(person["id"].as_u64(), Some(index as u64));
        let slug = person["slug"]
            .as_str()
            .expect("character slug must be a string");
        assert!(!slug.is_empty(), "character {index} has empty slug");
        assert!(slugs.insert(slug), "duplicate character slug: {slug}");
    }
}
