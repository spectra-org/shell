//! The reactions' unions in `spectra config schema` (127): `Trigger`,
//! `Cond` and `Action` as a `oneOf` of every registered kind, one key each
//! with its params' schema, so editors check them. The Nix options keep
//! them `anything` (a tagged union of recursive types has no clean Nix
//! option type); `advanced.checkConfig` runs the real check.

use serde_json::{Map, Value, json};
use spectra_core::reactions::{KindInfo, Registry};

/// `{ "<kind>": params }`, closed.
fn tagged(kind: &str, params: Value) -> Value {
    json!({
        "type": "object",
        "properties": { kind: params },
        "required": [kind],
        "additionalProperties": false
    })
}

/// The params' schema; its `$defs` move up to `root`.
fn params(k: &KindInfo, root: &mut Map<String, Value>) -> Value {
    let mut s = (k.schema)();
    if let Some(Value::Object(defs)) = s.as_object_mut().and_then(|o| o.remove("$defs")) {
        for (n, d) in defs {
            root.entry(n).or_insert(d);
        }
    }
    if let Some(o) = s.as_object_mut() {
        o.remove("$schema");
        o.remove("title");
        o.insert("description".into(), k.doc.into());
    }
    s
}

/// One union: bare names for kinds without params, else tagged tables.
fn union(doc: &str, core: Vec<Value>, kinds: &[&KindInfo], defs: &mut Map<String, Value>) -> Value {
    let bare: Vec<&str> = kinds
        .iter()
        .filter(|k| (k.check)(&Value::Null).is_ok())
        .map(|k| k.kind)
        .collect();
    let mut alts = core;
    if !bare.is_empty() {
        alts.push(json!({ "enum": bare }));
    }
    alts.extend(kinds.iter().map(|k| tagged(k.kind, params(k, defs))));
    json!({ "description": doc, "oneOf": alts })
}

/// Replaces `$defs/Trigger`, `Cond` and `Action` in `schema` with the
/// unions over `reg`.
pub fn extend(schema: &mut Value, reg: &Registry) {
    let mut defs = schema["$defs"].as_object().cloned().unwrap_or_default();
    let mode = json!({ "$ref": "#/$defs/Mode" });
    let mode_or_any = json!({ "anyOf": [mode, { "type": "null" }] });
    let triggers: Vec<&KindInfo> = reg.triggers.iter().map(|(k, _)| k).collect();
    let mut core = vec![json!({ "enum": ["daemon.start", "mode.start", "mode.stop"] })];
    core.push(tagged("mode.start", mode_or_any.clone()));
    core.push(tagged("mode.stop", mode_or_any));
    let trigger = union("A trigger (127).", core, &triggers, &mut defs);

    let cond_ref = json!({ "$ref": "#/$defs/Cond" });
    let list = json!({ "type": "array", "items": cond_ref });
    let clock = json!({ "type": "string", "pattern": "^([01][0-9]|2[0-3]):[0-5][0-9]$" });
    let days = json!({ "type": "array", "items": { "enum": ["mon", "tue", "wed", "thu", "fri", "sat", "sun"] } });
    let core = vec![
        tagged("mode", mode.clone()),
        tagged("not", cond_ref.clone()),
        tagged("any", list.clone()),
        tagged("all", list),
        tagged(
            "time",
            json!({ "type": "object", "properties": { "from": clock, "to": clock }, "required": ["from", "to"], "additionalProperties": false }),
        ),
        tagged("days", days),
    ];
    let conds: Vec<&KindInfo> = reg.conditions.iter().map(|(k, _)| k).collect();
    let cond = union("A condition (127).", core, &conds, &mut defs);

    let mut core: Vec<Value> = ["mode.on", "mode.off", "mode.auto"]
        .iter()
        .map(|k| tagged(k, mode.clone()))
        .collect();
    core.push(tagged("run", json!({ "$ref": "#/$defs/Command" })));
    core.push(tagged(
        "notify",
        json!({ "type": "object", "properties": { "title": { "type": "string" }, "body": { "type": "string" } }, "required": ["title"], "additionalProperties": false }),
    ));
    core.push(tagged(
        "delay",
        json!({ "anyOf": [
            { "type": "integer", "minimum": 0, "maximum": 3_600_000 },
            { "type": "object", "properties": { "ms": { "type": "integer", "minimum": 0, "maximum": 3_600_000 } }, "required": ["ms"], "additionalProperties": false }
        ] }),
    ));
    let actions: Vec<&KindInfo> = reg.actions.iter().collect();
    let action = union("An action (127).", core, &actions, &mut defs);

    defs.insert("Trigger".into(), trigger);
    defs.insert("Cond".into(), cond);
    defs.insert("Action".into(), action);
    if !defs.contains_key("Command") {
        let g = schemars::generate::SchemaSettings::draft2020_12().into_generator();
        let mut c = g
            .into_root_schema_for::<spectra_rules::model::Command>()
            .to_value();
        if let Some(o) = c.as_object_mut() {
            o.remove("$schema");
        }
        defs.insert("Command".into(), c);
    }
    schema["$defs"] = Value::Object(defs);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_unions_name_every_kind() {
        let mut s = super::super::json(super::super::File::Spectra);
        let reg = crate::features::registry(&crate::features::list(Default::default()).unwrap());
        extend(&mut s, &reg);
        let text = s["$defs"].to_string();
        for k in [
            "audio.capture",
            "focus.class",
            "sharing.held",
            "media.pause",
            "notifications.dnd",
            "wallpaper.set",
            "daemon.start",
            "\"run\"",
        ] {
            assert!(text.contains(k), "{k}");
        }
        assert!(s["$defs"]["Cond"]["oneOf"].as_array().unwrap().len() > 8);
        assert!(!text.contains("\"$schema\""), "params are subschemas");
    }
}
