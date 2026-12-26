//! A small JSON Schema check for what schemars writes (`$ref` into `$defs`,
//! `type`, `properties`, `required`, `additionalProperties`, `items`,
//! `enum`, `const`, `oneOf`/`anyOf`/`allOf`, `minimum`/`maximum`). Enough
//! to validate router messages in debug builds and tests without a large
//! validator dependency; unknown keywords pass.

use serde_json::Value;

/// `Err` names the first place that does not fit.
pub fn validate(schema: &Value, value: &Value) -> Result<(), String> {
    Check { root: schema }.at(schema, value, "$")
}

struct Check<'a> {
    root: &'a Value,
}

impl<'a> Check<'a> {
    fn resolve(&self, r: &str) -> Option<&'a Value> {
        let path = r.strip_prefix("#/")?;
        let mut v = self.root;
        for part in path.split('/') {
            v = v.get(part)?;
        }
        Some(v)
    }

    fn at(&self, s: &'a Value, v: &Value, path: &str) -> Result<(), String> {
        let obj = match s {
            Value::Bool(true) => return Ok(()),
            Value::Bool(false) => return Err(format!("{path}: not allowed")),
            Value::Object(o) => o,
            _ => return Ok(()),
        };
        if let Some(r) = obj.get("$ref").and_then(Value::as_str) {
            let t = self
                .resolve(r)
                .ok_or_else(|| format!("{path}: unknown $ref {r}"))?;
            self.at(t, v, path)?;
        }
        if let Some(t) = obj.get("type") {
            let ok = match t {
                Value::String(t) => is_type(t, v),
                Value::Array(ts) => ts.iter().filter_map(Value::as_str).any(|t| is_type(t, v)),
                _ => true,
            };
            if !ok {
                return Err(format!("{path}: expected {t}, got {}", short(v)));
            }
        }
        if let Some(c) = obj.get("const")
            && c != v
        {
            return Err(format!("{path}: expected {c}, got {}", short(v)));
        }
        if let Some(e) = obj.get("enum").and_then(Value::as_array)
            && !e.contains(v)
        {
            return Err(format!(
                "{path}: {} is not one of {}",
                short(v),
                Value::Array(e.clone())
            ));
        }
        if let Some(n) = v.as_f64() {
            if let Some(min) = obj.get("minimum").and_then(Value::as_f64)
                && n < min
            {
                return Err(format!("{path}: {n} < {min}"));
            }
            if let Some(max) = obj.get("maximum").and_then(Value::as_f64)
                && n > max
            {
                return Err(format!("{path}: {n} > {max}"));
            }
        }
        if let Some(all) = obj.get("allOf").and_then(Value::as_array) {
            for s in all {
                self.at(s, v, path)?;
            }
        }
        if let Some(any) = obj.get("anyOf").and_then(Value::as_array)
            && !any.iter().any(|s| self.at(s, v, path).is_ok())
        {
            return Err(self.none_fit(any, v, path));
        }
        if let Some(one) = obj.get("oneOf").and_then(Value::as_array) {
            let fits = one.iter().filter(|s| self.at(s, v, path).is_ok()).count();
            if fits == 0 {
                return Err(self.none_fit(one, v, path));
            }
            if fits > 1 {
                return Err(format!("{path}: fits {fits} of oneOf"));
            }
        }
        if let Value::Object(m) = v {
            let props = obj.get("properties").and_then(Value::as_object);
            for r in obj
                .get("required")
                .and_then(Value::as_array)
                .into_iter()
                .flatten()
            {
                if let Some(k) = r.as_str()
                    && !m.contains_key(k)
                {
                    return Err(format!("{path}: missing {k}"));
                }
            }
            for (k, x) in m {
                let p = format!("{path}.{k}");
                match props.and_then(|ps| ps.get(k)) {
                    Some(ps) => self.at(ps, x, &p)?,
                    None => match obj.get("additionalProperties") {
                        Some(Value::Bool(false)) => return Err(format!("{p}: unknown key")),
                        Some(a) => self.at(a, x, &p)?,
                        None => {}
                    },
                }
            }
        }
        if let (Value::Array(a), Some(items)) = (v, obj.get("items")) {
            for (i, x) in a.iter().enumerate() {
                self.at(items, x, &format!("{path}[{i}]"))?;
            }
        }
        Ok(())
    }

    /// The closest miss: the error of a variant whose tag matched, if any.
    fn none_fit(&self, variants: &'a [Value], v: &Value, path: &str) -> String {
        let errs: Vec<String> = variants
            .iter()
            .filter_map(|s| self.at(s, v, path).err())
            .collect();
        errs.iter()
            .find(|e| !e.contains("expected \""))
            .cloned()
            .unwrap_or_else(|| format!("{path}: {} fits no variant", short(v)))
    }
}

fn is_type(t: &str, v: &Value) -> bool {
    match t {
        "null" => v.is_null(),
        "boolean" => v.is_boolean(),
        "object" => v.is_object(),
        "array" => v.is_array(),
        "string" => v.is_string(),
        "number" => v.is_number(),
        "integer" => v.is_i64() || v.is_u64() || v.as_f64().is_some_and(|f| f.fract() == 0.0),
        _ => true,
    }
}

fn short(v: &Value) -> String {
    let s = v.to_string();
    if s.len() > 40 {
        format!("{}…", &s[..s.floor_char_boundary(40)])
    } else {
        s
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde::{Deserialize, Serialize};
    use serde_json::json;

    #[derive(Serialize, Deserialize, schemars::JsonSchema)]
    struct Net {
        name: String,
        #[schemars(range(min = 0.0, max = 1.0))]
        signal: f64,
    }

    #[derive(Serialize, Deserialize, schemars::JsonSchema)]
    struct State {
        enabled: bool,
        current: Option<Net>,
        networks: Vec<Net>,
    }

    #[derive(Serialize, Deserialize, schemars::JsonSchema)]
    #[serde(tag = "name", content = "args", rename_all = "snake_case")]
    enum Cmd {
        Connect { name: String, psk: String },
        Scan { on: bool },
        Stop,
    }

    #[test]
    fn state_shapes() {
        let s = crate::contract::schema_of::<State>();
        let ok =
            json!({"enabled": true, "current": null, "networks": [{"name": "a", "signal": 0.4}]});
        assert_eq!(validate(&s, &ok), Ok(()));
        let e = validate(&s, &json!({"enabled": 1, "current": null, "networks": []})).unwrap_err();
        assert!(e.contains("$.enabled"), "{e}");
        let e = validate(
            &s,
            &json!({"enabled": true, "current": {"name": "a", "signal": 2}, "networks": []}),
        )
        .unwrap_err();
        assert!(e.contains("current"), "{e}");
        let e = validate(
            &s,
            &json!({"enabled": true, "networks": [{"name": 3, "signal": 0}]}),
        )
        .unwrap_err();
        assert!(
            e.contains("missing current") || e.contains("networks[0]"),
            "{e}"
        );
    }

    #[test]
    fn tagged_commands() {
        let s = crate::contract::schema_of::<Cmd>();
        assert_eq!(
            validate(&s, &json!({"name": "scan", "args": {"on": true}})),
            Ok(())
        );
        assert_eq!(validate(&s, &json!({"name": "stop"})), Ok(()));
        let e = validate(&s, &json!({"name": "connect", "args": {"name": "x"}})).unwrap_err();
        assert!(e.contains("missing psk"), "{e}");
        assert!(validate(&s, &json!({"name": "fly"})).is_err());
    }
}
