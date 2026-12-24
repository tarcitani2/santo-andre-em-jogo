use godot::prelude::*;
use serde::Serialize;
use serde::de::DeserializeOwned;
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

/// Reads a dictionary written by a screen as a protocol type. Nothing when a field is
/// missing, unknown or of another type. GDScript hands typed and plain collections alike, and
/// asking for the wrong one of them would abort the game.
pub fn from_dictionary<T: DeserializeOwned>(value: &AnyDictionary) -> Option<T> {
    serde_json::from_value(from_variant(&value.to_variant())?).ok()
}

/// Only what JSON can carry: anything else is a mistake of the screen.
fn from_variant(value: &Variant) -> Option<Value> {
    Some(match value.get_type() {
        VariantType::NIL => Value::Null,
        VariantType::BOOL => value.to::<bool>().into(),
        VariantType::INT => value.to::<i64>().into(),
        VariantType::FLOAT => value.to::<f64>().into(),
        VariantType::STRING | VariantType::STRING_NAME => value.stringify().to_string().into(),
        VariantType::DICTIONARY => {
            let fields = value.to::<AnyDictionary>();
            let pairs = fields.iter_shared().map(|(key, value)| {
                let key = key.stringify().to_string();
                Some((key, from_variant(&value)?))
            });
            Value::Object(pairs.collect::<Option<_>>()?)
        }
        VariantType::ARRAY => {
            let items = value.to::<AnyArray>();
            let values = items.iter_shared().map(|item| from_variant(&item));
            Value::Array(values.collect::<Option<_>>()?)
        }
        VariantType::PACKED_INT32_ARRAY => value.to::<PackedInt32Array>().to_vec().into(),
        VariantType::PACKED_INT64_ARRAY => value.to::<PackedInt64Array>().to_vec().into(),
        _ => return None,
    })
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
