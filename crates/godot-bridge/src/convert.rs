use godot::prelude::*;
use serde::Serialize;
use serde_json::Value;

/// Turns a protocol type into plain Godot dictionaries. Whole numbers stay whole, which
/// Godot's own JSON parser would not guarantee.
pub fn to_dictionary(value: &impl Serialize) -> VarDictionary {
    match serde_json::to_value(value) {
        Ok(Value::Object(fields)) => dictionary(&fields),
        other => {
            godot_error!("expected an object to send to Godot, got {other:?}");
            VarDictionary::new()
        }
    }
}

pub fn to_array(values: &[impl Serialize]) -> VarArray {
    values
        .iter()
        .map(|value| to_dictionary(value).to_variant())
        .collect()
}

fn dictionary(fields: &serde_json::Map<String, Value>) -> VarDictionary {
    let mut result = VarDictionary::new();
    for (key, value) in fields {
        result.set(&key.to_variant(), &to_variant(value));
    }
    result
}

fn to_variant(value: &Value) -> Variant {
    match value {
        Value::Null => Variant::nil(),
        Value::Bool(value) => value.to_variant(),
        Value::Number(value) => value.as_i64().map_or_else(
            || value.as_f64().unwrap_or_default().to_variant(),
            |it| it.to_variant(),
        ),
        Value::String(value) => value.to_variant(),
        Value::Array(values) => values
            .iter()
            .map(to_variant)
            .collect::<VarArray>()
            .to_variant(),
        Value::Object(fields) => dictionary(fields).to_variant(),
    }
}
