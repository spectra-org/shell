//! A contract's schema as QML sees it: its commands and events with their
//! parameters (name, QML type), in the Rust declaration order.

use serde_json::Value;
use spectra_router::contract::{resolve, tag_of, variants};

/// `set_enabled` → `setEnabled`.
pub fn camel(s: &str) -> String {
    let mut out = String::new();
    let mut up = false;
    for c in s.chars() {
        if c == '_' || c == '-' {
            up = true;
        } else if up {
            out.extend(c.to_uppercase());
            up = false;
        } else {
            out.push(c);
        }
    }
    out
}

fn qml_type(root: &Value, s: &Value) -> &'static str {
    match resolve(root, s).get("type").and_then(Value::as_str) {
        Some("string") => "string",
        Some("boolean") => "bool",
        Some("integer") => "int",
        Some("number") => "real",
        _ => "var",
    }
}

/// A parameter: its name and QML type.
pub type Param = (String, &'static str);

/// A command's arguments or an event's data, in the Rust declaration order
/// (`required`), the rest after.
pub fn params(root: &Value, s: Option<&Value>) -> Vec<Param> {
    let Some(s) = s.map(|s| resolve(root, s)) else {
        return Vec::new();
    };
    let Some(props) = s.get("properties").and_then(Value::as_object) else {
        return Vec::new();
    };
    let mut names: Vec<String> = s
        .get("required")
        .and_then(Value::as_array)
        .into_iter()
        .flatten()
        .filter_map(|v| v.as_str().map(String::from))
        .collect();
    for k in props.keys() {
        if !names.contains(k) {
            names.push(k.clone());
        }
    }
    names
        .into_iter()
        .map(|n| {
            let t = qml_type(root, &props[&n]);
            (n, t)
        })
        .collect()
}

/// A command or event: its name, its description and its parameters.
pub type Member = (String, String, Vec<Param>);

/// Each variant of a tagged enum schema; `content` names its parameters'
/// property (`args`, `data`).
pub fn members(schema: &Value, content: &str) -> Vec<Member> {
    variants(schema)
        .into_iter()
        .filter_map(|v| {
            let name = tag_of(v, "name")?;
            let about = v
                .get("description")
                .and_then(Value::as_str)
                .unwrap_or("")
                .replace('\n', " ");
            let p = params(schema, v.get("properties").and_then(|p| p.get(content)));
            Some((name, about, p))
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_and_params() {
        assert_eq!(camel("set_enabled"), "setEnabled");
        assert_eq!(camel("wrong-password"), "wrongPassword");
        let net = spectra_contracts::get("network@1");
        let cmds = members(&net.spec.command, "args");
        let connect = cmds.iter().find(|c| c.0 == "connect").unwrap();
        assert_eq!(
            connect.2,
            [
                ("name".to_string(), "string"),
                ("psk".to_string(), "string")
            ]
        );
        let ev = members(&net.spec.event, "data");
        assert_eq!(
            ev[0].2,
            [
                ("name".to_string(), "string"),
                ("wrongPassword".to_string(), "bool")
            ]
        );
        let radios = spectra_contracts::get("radios@1");
        let block = &members(&radios.spec.command, "args")[0];
        assert_eq!(
            block.2,
            [
                ("radio".to_string(), "string"),
                ("blocked".to_string(), "bool")
            ]
        );
    }
}
