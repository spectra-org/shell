//! A setting's value picked at random (136): `{ random = [a, b, c],
//! every = "45m" }`, rolled by the engine; the feature sees only the pick.

use serde_json::Value;

#[derive(Clone, Debug, PartialEq)]
pub struct Random {
    pub values: Vec<Value>,
    /// Re-rolled this often while the mode wins the setting; none: once
    /// per start.
    pub every: Option<u64>,
}

impl Random {
    /// `Some` when `v` is a random value (a table with `random`), with the
    /// error when its shape is wrong.
    pub fn of(v: &Value) -> Option<Result<Random, String>> {
        let o = v.as_object()?;
        let list = o.get("random")?;
        Some(Self::parse(o, list))
    }

    fn parse(o: &serde_json::Map<String, Value>, list: &Value) -> Result<Random, String> {
        if let Some(k) = o.keys().find(|k| *k != "random" && *k != "every") {
            return Err(format!("random: unknown key {k:?} (random, every)"));
        }
        let values = list
            .as_array()
            .filter(|a| !a.is_empty())
            .ok_or("random: needs a non-empty list")?
            .clone();
        let every = match o.get("every") {
            None => None,
            Some(e) => {
                let s = e.as_str().ok_or("random: every is a duration (\"45m\")")?;
                Some(duration(s)?)
            }
        };
        Ok(Random { values, every })
    }
}

/// `"90s"`, `"45m"`, `"2h"` in seconds; at least a minute.
fn duration(s: &str) -> Result<u64, String> {
    let bad = || format!("random: every is \"<n>s|m|h\", at least 1m, got {s:?}");
    let t = s.trim();
    let (n, unit) = t.split_at(t.char_indices().last().map_or(0, |(i, _)| i));
    let n: u64 = n.parse().map_err(|_| bad())?;
    let secs = match unit {
        "s" => n,
        "m" => n * 60,
        "h" => n * 3600,
        _ => return Err(bad()),
    };
    if !(60..=7 * 86_400).contains(&secs) {
        return Err(bad());
    }
    Ok(secs)
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn shapes() {
        assert_eq!(Random::of(&json!("forest")), None);
        assert_eq!(Random::of(&json!({"name": "x"})), None);
        assert_eq!(
            Random::of(&json!({"random": ["a", "b"], "every": "45m"})),
            Some(Ok(Random {
                values: vec![json!("a"), json!("b")],
                every: Some(2700)
            }))
        );
        assert_eq!(
            Random::of(&json!({"random": [1]})).unwrap().unwrap().every,
            None
        );
        for bad in [
            json!({"random": []}),
            json!({"random": "a"}),
            json!({"random": ["a"], "every": "30s"}),
            json!({"random": ["a"], "every": "5x"}),
            json!({"random": ["a"], "often": "5m"}),
        ] {
            assert!(Random::of(&bad).unwrap().is_err(), "{bad}");
        }
    }
}
