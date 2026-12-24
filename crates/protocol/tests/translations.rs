//! The client must explain, in Portuguese, every code that this build can produce.

use sa_protocol::all_error_codes;

const MESSAGES: &str = include_str!("../../../client/scripts/text/messages.gd");

#[test]
fn every_error_code_has_a_translation() {
    let missing: Vec<_> = all_error_codes()
        .filter(|code| !MESSAGES.contains(&format!("\"{code}\":")))
        .collect();
    assert!(missing.is_empty(), "add to messages.gd: {missing:?}");
}
