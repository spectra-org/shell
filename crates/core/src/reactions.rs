//! What a feature offers the reactions engine (127): its trigger,
//! condition and action kinds and its settings. The engine (spectra-rules)
//! reads these; the core names no feature.

use std::collections::BTreeMap;
use std::sync::Arc;

use serde::de::DeserializeOwned;
use serde_json::Value;

use crate::bus::Event;
use crate::model::Mode;

/// Whether an event makes a condition true (`Some(true)`), false
/// (`Some(false)`) or says nothing about it (`None`); its params first.
pub type Observe = Arc<dyn Fn(&Value, &Event) -> Option<bool> + Send + Sync>;

/// The trigger's data when an event fires it (its params first).
pub type Match = Arc<dyn Fn(&Value, &Event) -> Option<Value> + Send + Sync>;

/// A kind's name, docs and params type.
#[derive(Clone)]
pub struct KindInfo {
    /// `<feature>.<name>`.
    pub kind: &'static str,
    pub doc: &'static str,
    /// Checks the params against the registered type.
    pub check: fn(&Value) -> Result<(), String>,
    /// The params' JSON Schema.
    pub schema: fn() -> Value,
}

/// A setting a mode can hold (`set`).
#[derive(Clone)]
pub struct SettingInfo {
    /// `<feature>.<name>`.
    pub key: &'static str,
    pub doc: &'static str,
    pub default: Value,
    pub check: fn(&Value) -> Result<(), String>,
}

/// A setting a feature's own config key adds to a mode (`except_modes`
/// → `idle.hold` on those modes); shown with its source.
#[derive(Clone, Debug, PartialEq)]
pub struct ModeSet {
    pub mode: Mode,
    pub key: &'static str,
    pub value: Value,
    /// e.g. `config: idle.except_modes`.
    pub source: String,
}

/// Everything one feature registers; `Registry::default()` registers nothing.
#[derive(Clone, Default)]
pub struct Registry {
    pub triggers: Vec<(KindInfo, Match)>,
    pub conditions: Vec<(KindInfo, Observe)>,
    pub actions: Vec<KindInfo>,
    pub settings: Vec<SettingInfo>,
    pub mode_sets: Vec<ModeSet>,
}

fn check<T: DeserializeOwned>(v: &Value) -> Result<(), String> {
    // A parameterless kind is written bare (`on = "game.start"`): null.
    let v = if v.is_null() {
        Value::Object(Default::default())
    } else {
        v.clone()
    };
    serde_json::from_value::<T>(v)
        .map(|_| ())
        .map_err(|e| e.to_string())
}

fn schema<T: schemars::JsonSchema>() -> Value {
    serde_json::to_value(schemars::schema_for!(T)).unwrap_or(Value::Null)
}

fn info<T: DeserializeOwned + schemars::JsonSchema>(
    kind: &'static str,
    doc: &'static str,
) -> KindInfo {
    KindInfo {
        kind,
        doc,
        check: check::<T>,
        schema: schema::<T>,
    }
}

impl Registry {
    pub fn new() -> Self {
        Self::default()
    }

    /// An event kind rules start on (`on = { "<kind>" = params }`).
    pub fn trigger<T: DeserializeOwned + schemars::JsonSchema>(
        mut self,
        kind: &'static str,
        doc: &'static str,
        matches: impl Fn(&Value, &Event) -> Option<Value> + Send + Sync + 'static,
    ) -> Self {
        self.triggers
            .push((info::<T>(kind, doc), Arc::new(matches)));
        self
    }

    /// A state that holds or not (`active_while`, `when`).
    pub fn condition<T: DeserializeOwned + schemars::JsonSchema>(
        mut self,
        kind: &'static str,
        doc: &'static str,
        observe: impl Fn(&Value, &Event) -> Option<bool> + Send + Sync + 'static,
    ) -> Self {
        self.conditions
            .push((info::<T>(kind, doc), Arc::new(observe)));
        self
    }

    /// A one-shot the feature carries out on `Event::Action`.
    pub fn action<T: DeserializeOwned + schemars::JsonSchema>(
        mut self,
        kind: &'static str,
        doc: &'static str,
    ) -> Self {
        self.actions.push(info::<T>(kind, doc));
        self
    }

    /// A setting modes hold; the feature gets it in `Event::Settings`.
    pub fn setting<T: DeserializeOwned + serde::Serialize>(
        mut self,
        key: &'static str,
        doc: &'static str,
        default: T,
    ) -> Self {
        self.settings.push(SettingInfo {
            key,
            doc,
            default: serde_json::to_value(default).unwrap_or(Value::Null),
            check: |v| {
                serde_json::from_value::<T>(v.clone())
                    .map(|_| ())
                    .map_err(|e| e.to_string())
            },
        });
        self
    }

    /// `mode` holds `key = value`, from the feature's own config.
    pub fn mode_set(
        mut self,
        mode: Mode,
        key: &'static str,
        value: impl serde::Serialize,
        source: impl Into<String>,
    ) -> Self {
        self.mode_sets.push(ModeSet {
            mode,
            key,
            value: serde_json::to_value(value).unwrap_or(Value::Null),
            source: source.into(),
        });
        self
    }

    /// `key = true` on every mode a `[<feature>.modes]` map marks
    /// `"hidden"` (the old keys as sugar).
    pub fn hidden_in(
        self,
        key: &'static str,
        modes: &BTreeMap<String, crate::model::ModeView>,
        source: &str,
    ) -> Self {
        modes
            .iter()
            .filter(|(_, v)| **v == crate::model::ModeView::Hidden)
            .filter_map(|(m, _)| Mode::parse(m).ok())
            .fold(self, |r, m| r.mode_set(m, key, true, source))
    }

    /// Several features' registries as one.
    pub fn merge(mut self, o: Registry) -> Self {
        self.triggers.extend(o.triggers);
        self.conditions.extend(o.conditions);
        self.actions.extend(o.actions);
        self.settings.extend(o.settings);
        self.mode_sets.extend(o.mode_sets);
        self
    }
}

/// One name or a list (`"zoom"` or `["zoom", "teams-for-linux"]`),
/// matched without regard to case.
#[derive(Clone, Debug, serde::Deserialize, schemars::JsonSchema)]
#[serde(untagged)]
pub enum Names {
    One(String),
    Many(Vec<String>),
}

impl Names {
    pub fn matches(&self, s: &str) -> bool {
        match self {
            Names::One(n) => n.eq_ignore_ascii_case(s),
            Names::Many(v) => v.iter().any(|n| n.eq_ignore_ascii_case(s)),
        }
    }

    /// `params` read as names; `None` when they are not.
    pub fn from_params(params: &Value) -> Option<Names> {
        serde_json::from_value(params.clone()).ok()
    }
}

/// No params: a kind written bare, or `{}`.
#[derive(serde::Deserialize, schemars::JsonSchema)]
#[serde(deny_unknown_fields)]
pub struct NoParams {}

/// One feature's resolved settings (`Event::Settings`): key without the
/// feature prefix → value.
pub type Settings = BTreeMap<String, Value>;

/// The value of `key` in `s`, typed, else `default`.
pub fn get<T: DeserializeOwned>(s: &Settings, key: &str, default: T) -> T {
    s.get(key)
        .and_then(|v| serde_json::from_value(v.clone()).ok())
        .unwrap_or(default)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn checks_params_against_the_type() {
        #[derive(serde::Deserialize, schemars::JsonSchema)]
        #[allow(dead_code)]
        struct P {
            restore: bool,
        }
        let r = Registry::new()
            .action::<P>("media.pause", "Pause")
            .action::<NoParams>("x.go", "Go");
        let p = &r.actions[0];
        assert!((p.check)(&serde_json::json!({"restore": true})).is_ok());
        assert!((p.check)(&serde_json::json!({"restore": 1})).is_err());
        assert!((r.actions[1].check)(&Value::Null).is_ok());
        assert!((r.actions[1].check)(&serde_json::json!({"y": 1})).is_err());
        assert!((p.schema)()["properties"]["restore"].is_object());
    }

    #[test]
    fn settings_check_and_read() {
        let r = Registry::new().setting("stats.panel", "Panel", false);
        assert!((r.settings[0].check)(&Value::Bool(true)).is_ok());
        assert!((r.settings[0].check)(&Value::from("x")).is_err());
        let s: Settings = [("panel".to_string(), Value::Bool(true))].into();
        assert!(get(&s, "panel", false));
        assert!(!get(&s, "other", false));
    }
}
