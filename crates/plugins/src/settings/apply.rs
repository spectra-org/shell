//! The config's `[plugins.<name>.settings]` against the schema: what the
//! plugin gets (a bad or missing value: the default) and the rows Settings
//! shows (a bad value with its reason, keys the schema doesn't declare).

use std::collections::BTreeMap;

use serde_json::Value;
use spectra_core::model::SettingRow;

use super::{Schema, Spec};

pub struct Applied {
    /// What the program (`welcome`, `SPECTRA_SETTINGS`) and the look get.
    pub values: BTreeMap<String, Value>,
    /// Declared keys first (in the schema's order), then the others.
    pub rows: Vec<SettingRow>,
    /// `key: why` per refused value.
    pub errors: Vec<String>,
    /// Keys the config sets that the schema doesn't declare (passed on).
    pub undeclared: Vec<String>,
}

fn row(key: &str, s: &Spec) -> SettingRow {
    SettingRow {
        key: key.to_string(),
        kind: s.kind.word().to_string(),
        description: s.description.clone(),
        default: s.default.clone().unwrap_or(Value::Null),
        min: s.min,
        max: s.max,
        unit: s.unit.clone(),
        integer: s.integer,
        max_length: s.max_length,
        choices: s.choices.clone(),
        fields: s.fields.keys().cloned().collect(),
        ..Default::default()
    }
}

/// Without a schema every value passes as it is.
pub fn apply(schema: &Schema, given: &BTreeMap<String, Value>) -> Applied {
    let mut out = Applied {
        values: BTreeMap::new(),
        rows: Vec::new(),
        errors: Vec::new(),
        undeclared: Vec::new(),
    };
    for (k, s) in schema {
        let mut r = row(k, s);
        match given.get(k) {
            Some(v) => {
                r.set = true;
                r.value = v.clone();
                match s.check(v) {
                    Ok(()) => {
                        out.values.insert(k.clone(), v.clone());
                    }
                    Err(why) => {
                        out.errors.push(format!("{k}: {why}"));
                        r.error = why;
                        if let Some(d) = &s.default {
                            out.values.insert(k.clone(), d.clone());
                        }
                    }
                }
            }
            None => {
                if let Some(d) = &s.default {
                    r.value = d.clone();
                    out.values.insert(k.clone(), d.clone());
                }
            }
        }
        out.rows.push(r);
    }
    for (k, v) in given.iter().filter(|(k, _)| !schema.contains_key(*k)) {
        if !schema.is_empty() {
            out.undeclared.push(k.clone());
        }
        out.values.insert(k.clone(), v.clone());
        out.rows.push(SettingRow {
            key: k.clone(),
            value: v.clone(),
            set: true,
            ..Default::default()
        });
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn schema() -> Schema {
        #[derive(serde::Deserialize)]
        struct W {
            settings: Schema,
        }
        let t = "[settings.wait]\ntype = \"number\"\ndefault = 1\nmax = 10\n\
                 [settings.names]\ntype = \"list\"\ndefault = [\"Home\"]\n\
                 [settings.mode]\ntype = \"choice\"\nchoices = [\"a\"]\n";
        toml::from_str::<W>(t).unwrap().settings
    }

    fn given(v: Value) -> BTreeMap<String, Value> {
        serde_json::from_value(v).unwrap()
    }

    #[test]
    fn fills_defaults_and_keeps_good_values() {
        let a = apply(&schema(), &given(json!({"wait": 2})));
        assert_eq!(a.values, given(json!({"wait": 2, "names": ["Home"]})));
        assert!(a.errors.is_empty() && a.undeclared.is_empty());
        let wait = a.rows.iter().find(|r| r.key == "wait").unwrap();
        assert!(wait.set && wait.value == json!(2) && wait.default == json!(1));
        let mode = a.rows.iter().find(|r| r.key == "mode").unwrap();
        assert!(!mode.set && mode.value.is_null() && mode.choices == ["a"]);
    }

    #[test]
    fn a_bad_value_gets_the_default_and_a_reason() {
        let a = apply(&schema(), &given(json!({"wait": 50})));
        assert_eq!(a.values["wait"], json!(1));
        assert_eq!(a.errors, ["wait: above 10"]);
        let wait = a.rows.iter().find(|r| r.key == "wait").unwrap();
        assert_eq!(
            (wait.value.clone(), wait.error.as_str()),
            (json!(50), "above 10")
        );
    }

    #[test]
    fn passes_undeclared_keys_on() {
        let a = apply(&schema(), &given(json!({"extra": true})));
        assert_eq!(a.undeclared, ["extra"]);
        assert_eq!(a.values["extra"], json!(true));
        let r = a.rows.last().unwrap();
        assert_eq!((r.key.as_str(), r.kind.as_str()), ("extra", ""));
        // No schema: nothing is "undeclared", every value is a row.
        let none = apply(&Schema::new(), &given(json!({"max": 5})));
        assert!(none.undeclared.is_empty());
        assert_eq!(none.values["max"], json!(5));
        assert_eq!(none.rows.len(), 1);
    }
}
