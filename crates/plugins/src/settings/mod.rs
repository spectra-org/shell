//! A plugin's declared settings (185): `[settings.<key>]` in `plugin.toml`,
//! each a type, a default, a description and its limits. Spectra checks the
//! config's values against them, fills in the defaults and shows them as
//! rows in Settings › Plugins (`apply`).

mod apply;

pub use apply::{Applied, apply};

use std::collections::BTreeMap;

use serde::Deserialize;
use serde_json::Value;

/// A setting's type.
#[derive(Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum Kind {
    Bool,
    Number,
    String,
    Choice,
    List,
}

impl Kind {
    pub fn word(self) -> &'static str {
        match self {
            Kind::Bool => "bool",
            Kind::Number => "number",
            Kind::String => "string",
            Kind::Choice => "choice",
            Kind::List => "list",
        }
    }
}

/// One `[settings.<key>]` (or a list item's field).
#[derive(Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Spec {
    #[serde(rename = "type")]
    pub kind: Kind,
    pub default: Option<Value>,
    #[serde(default)]
    pub description: String,
    /// number: the range and the unit shown after it; `integer`: whole numbers.
    pub min: Option<f64>,
    pub max: Option<f64>,
    #[serde(default)]
    pub unit: String,
    #[serde(default)]
    pub integer: bool,
    /// string: the most characters.
    pub max_length: Option<usize>,
    /// choice: the allowed values.
    #[serde(default)]
    pub choices: Vec<String>,
    /// list: each item a table of these fields (none: a list of strings).
    #[serde(default)]
    pub fields: BTreeMap<String, Spec>,
}

pub type Schema = BTreeMap<String, Spec>;

/// A key: letters, digits and `_` (a Nix attribute and a TOML bare key).
fn key_ok(k: &str) -> bool {
    !k.is_empty() && k.chars().all(|c| c.is_ascii_alphanumeric() || c == '_')
}

/// The schema itself is sound: keys, limits that fit the type, a default
/// that passes its own check. `Err`: `settings.<key>: why`.
pub fn validate(schema: &Schema) -> Result<(), String> {
    for (k, s) in schema {
        let at = |why: String| format!("settings.{k}: {why}");
        if !key_ok(k) {
            return Err(at("a key is letters, digits and _".into()));
        }
        s.sound().map_err(at)?;
        for (f, fs) in &s.fields {
            if !key_ok(f) {
                return Err(at(format!("field {f}: letters, digits and _")));
            }
            if fs.kind == Kind::List {
                return Err(at(format!("field {f}: no lists in a list")));
            }
            fs.sound().map_err(|e| at(format!("field {f}: {e}")))?;
        }
    }
    Ok(())
}

impl Spec {
    fn sound(&self) -> Result<(), String> {
        let only = |cond: bool, what: &str, kind: &str| {
            if cond {
                Err(format!("{what} is for a {kind}"))
            } else {
                Ok(())
            }
        };
        only(
            self.kind != Kind::Number && (self.min.is_some() || self.max.is_some()),
            "min/max",
            "number",
        )?;
        only(
            self.kind != Kind::Number && self.integer,
            "integer",
            "number",
        )?;
        only(
            self.kind != Kind::String && self.max_length.is_some(),
            "max_length",
            "string",
        )?;
        only(
            self.kind != Kind::Choice && !self.choices.is_empty(),
            "choices",
            "choice",
        )?;
        only(
            self.kind != Kind::List && !self.fields.is_empty(),
            "fields",
            "list",
        )?;
        if self.kind == Kind::Choice && self.choices.is_empty() {
            return Err("a choice needs choices".into());
        }
        if let (Some(lo), Some(hi)) = (self.min, self.max)
            && lo > hi
        {
            return Err(format!("min {lo} is above max {hi}"));
        }
        if let Some(d) = &self.default {
            self.check(d).map_err(|e| format!("the default: {e}"))?;
        }
        Ok(())
    }

    /// A value fits: `Err` says why not, as Settings shows it.
    pub fn check(&self, v: &Value) -> Result<(), String> {
        match self.kind {
            Kind::Bool if !v.is_boolean() => Err("not true or false".into()),
            Kind::Number => {
                let Some(n) = v.as_f64() else {
                    return Err("not a number".into());
                };
                if self.integer && n.fract() != 0.0 {
                    return Err("not a whole number".into());
                }
                let unit = |x: f64| format!("{}{}", num(x), self.unit);
                match (self.min, self.max) {
                    (Some(lo), _) if n < lo => Err(format!("below {}", unit(lo))),
                    (_, Some(hi)) if n > hi => Err(format!("above {}", unit(hi))),
                    _ => Ok(()),
                }
            }
            Kind::String | Kind::Choice => {
                let Some(s) = v.as_str() else {
                    return Err("not text".into());
                };
                if let Some(max) = self.max_length
                    && s.chars().count() > max
                {
                    return Err(format!("longer than {max} characters"));
                }
                if self.kind == Kind::Choice && !self.choices.iter().any(|c| c == s) {
                    return Err(format!("not one of {}", self.choices.join(", ")));
                }
                Ok(())
            }
            Kind::List => {
                let Some(items) = v.as_array() else {
                    return Err("not a list".into());
                };
                for (i, item) in items.iter().enumerate() {
                    self.check_item(item)
                        .map_err(|e| format!("item {}: {e}", i + 1))?;
                }
                Ok(())
            }
            _ => Ok(()),
        }
    }

    fn check_item(&self, item: &Value) -> Result<(), String> {
        if self.fields.is_empty() {
            return if item.is_string() {
                Ok(())
            } else {
                Err("not text".into())
            };
        }
        let Some(t) = item.as_object() else {
            return Err("not a table".into());
        };
        if let Some(k) = t.keys().find(|k| !self.fields.contains_key(*k)) {
            return Err(format!("no field {k}"));
        }
        for (f, fs) in &self.fields {
            match t.get(f) {
                Some(v) => fs.check(v).map_err(|e| format!("{f}: {e}"))?,
                None if fs.default.is_none() => return Err(format!("{f} is missing")),
                None => {}
            }
        }
        Ok(())
    }
}

/// `1` not `1.0`.
fn num(x: f64) -> String {
    if x.fract() == 0.0 {
        format!("{}", x as i64)
    } else {
        format!("{x}")
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn schema(toml: &str) -> Schema {
        #[derive(Deserialize)]
        struct W {
            settings: Schema,
        }
        toml::from_str::<W>(toml).unwrap().settings
    }

    #[test]
    fn checks_each_type() {
        let s = schema(
            "[settings.n]\ntype = \"number\"\nmin = 0\nmax = 10\nunit = \" s\"\ninteger = true\n\
             [settings.c]\ntype = \"choice\"\nchoices = [\"a\", \"b\"]\n\
             [settings.t]\ntype = \"string\"\nmax_length = 3\n\
             [settings.b]\ntype = \"bool\"\n\
             [settings.l]\ntype = \"list\"\n",
        );
        validate(&s).unwrap();
        assert_eq!(s["n"].check(&json!(4)), Ok(()));
        assert_eq!(s["n"].check(&json!(11)), Err("above 10 s".into()));
        assert_eq!(s["n"].check(&json!(1.5)), Err("not a whole number".into()));
        assert_eq!(s["n"].check(&json!("4")), Err("not a number".into()));
        assert_eq!(s["c"].check(&json!("z")), Err("not one of a, b".into()));
        assert_eq!(
            s["t"].check(&json!("abcd")),
            Err("longer than 3 characters".into())
        );
        assert_eq!(s["b"].check(&json!(1)), Err("not true or false".into()));
        assert_eq!(
            s["l"].check(&json!(["x", 2])),
            Err("item 2: not text".into())
        );
    }

    #[test]
    fn checks_lists_of_tables() {
        let s = schema(
            "[settings.zones]\ntype = \"list\"\n\
             [settings.zones.fields]\nlabel = { type = \"string\" }\nshort = { type = \"string\", max_length = 4 }\n",
        );
        validate(&s).unwrap();
        let z = &s["zones"];
        assert_eq!(
            z.check(&json!([{"label": "Tokyo", "short": "TYO"}])),
            Ok(())
        );
        assert_eq!(
            z.check(&json!([{"label": "A", "short": "TOOLONG"}])),
            Err("item 1: short: longer than 4 characters".into())
        );
        assert_eq!(
            z.check(&json!([{"label": "A"}])),
            Err("item 1: short is missing".into())
        );
        assert_eq!(
            z.check(&json!([{"label": "A", "short": "a", "tz": "x"}])),
            Err("item 1: no field tz".into())
        );
    }

    #[test]
    fn refuses_an_unsound_schema() {
        let bad = |t: &str| validate(&schema(t)).unwrap_err();
        assert_eq!(
            bad("[settings.c]\ntype = \"choice\"\n"),
            "settings.c: a choice needs choices"
        );
        assert_eq!(
            bad("[settings.s]\ntype = \"string\"\nmin = 1\n"),
            "settings.s: min/max is for a number"
        );
        assert_eq!(
            bad("[settings.n]\ntype = \"number\"\nmax = 1\ndefault = 2\n"),
            "settings.n: the default: above 1"
        );
        assert_eq!(
            bad("[settings.a-b]\ntype = \"bool\"\n"),
            "settings.a-b: a key is letters, digits and _"
        );
        #[derive(Deserialize)]
        #[allow(dead_code)]
        struct W {
            settings: Schema,
        }
        let live = toml::from_str::<W>("[settings.x]\ntype = \"bool\"\nlive = true\n");
        assert!(
            live.is_err(),
            "no live key: settings are read-only (185 PT1)"
        );
    }
}
