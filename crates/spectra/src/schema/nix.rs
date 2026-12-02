//! JSON Schema to typed home-manager options.
//!
//! One Nix file per config file: a function `{ lib, o }` (`o` is
//! `spectra-org/kit/nix/options/lib.nix`: `o.opt`, `o.req`) returning the file's options.
//! Every setting is `nullOr <type>` with default `null`: unset leaves the
//! Rust default, which is shown in the docs, so the Rust types stay the one
//! source of truth and the written TOML holds only what was set.

use std::collections::BTreeSet;
use std::fmt::Write;

use serde_json::{Map, Value};

use super::File;

const HEADER: &str = "\
# Generated from Spectra's Rust config types (107). Do not edit by hand:
# run tools/nix-options/gen (the test crates/spectra/tests/nix_options.rs
# fails while this file and the Rust types differ).
";

/// The Nix options of `file`.
pub fn render(file: File) -> String {
    render_schema(&super::json(file))
}

/// The Nix options of a root schema.
pub fn render_schema(root: &Value) -> String {
    let empty = Map::new();
    let defs = root
        .get("$defs")
        .and_then(Value::as_object)
        .unwrap_or(&empty);
    let g = Gen { defs };
    let mut out = String::from(HEADER);
    out.push_str("{ lib, o }:\nlet\n  t = lib.types;\n");
    // Only the defs reachable from the root, in name order.
    let mut used = BTreeSet::new();
    g.collect(root, &mut used);
    for name in &used {
        let def = &defs[name.as_str()];
        let _ = writeln!(out, "  d.{} = {};", ident(name), g.def_type(def, 1));
    }
    out.push_str("in\n");
    out.push_str(&g.options(root, 0));
    out.push('\n');
    out
}

struct Gen<'a> {
    defs: &'a Map<String, Value>,
}

impl Gen<'_> {
    fn def(&self, r: &str) -> Option<(&str, &Value)> {
        let name = r.strip_prefix("#/$defs/")?;
        self.defs.get_key_value(name).map(|(k, v)| (k.as_str(), v))
    }

    /// Every def `v` refers to, directly or through other defs.
    fn collect(&self, v: &Value, used: &mut BTreeSet<String>) {
        match v {
            Value::Object(m) => {
                if let Some((name, def)) = m
                    .get("$ref")
                    .and_then(Value::as_str)
                    .and_then(|r| self.def(r))
                    && used.insert(name.to_string())
                {
                    self.collect(def, used);
                }
                for (k, x) in m {
                    if k != "$defs" && k != "default" {
                        self.collect(x, used);
                    }
                }
            }
            Value::Array(a) => a.iter().for_each(|x| self.collect(x, used)),
            _ => {}
        }
    }

    /// A def's binding: a submodule for a struct, else its type.
    fn def_type(&self, def: &Value, ind: usize) -> String {
        if def.get("properties").is_some() {
            format!("t.submodule {{ options = {}; }}", self.options(def, ind))
        } else {
            self.ty(def, ind).0
        }
    }

    /// `{ name = o.opt { … }; … }` for an object schema.
    fn options(&self, obj: &Value, ind: usize) -> String {
        let pad = "  ".repeat(ind + 1);
        let required: BTreeSet<&str> = obj
            .get("required")
            .and_then(Value::as_array)
            .map(|a| a.iter().filter_map(Value::as_str).collect())
            .unwrap_or_default();
        let Some(props) = obj.get("properties").and_then(Value::as_object) else {
            return "{ }".into();
        };
        let mut s = String::from("{\n");
        for (name, p) in props {
            let (ty, _) = self.ty(p, ind + 1);
            let desc = self.description(p);
            let req = required.contains(name.as_str()) && p.get("default").is_none();
            let _ = write!(
                s,
                "{pad}{} = o.{} {{ type = {ty};",
                ident(name),
                if req { "req" } else { "opt" }
            );
            if !desc.is_empty() {
                let _ = write!(s, " description = {};", string(&desc));
            }
            if let Some(d) = p.get("default") {
                let _ = write!(s, " rust = {};", literal(d));
            }
            s.push_str(" };\n");
        }
        s.push_str(&"  ".repeat(ind));
        s.push('}');
        s
    }

    /// The field's own doc, else its type's, plus the values' docs.
    fn description(&self, p: &Value) -> String {
        let target = self.target(p);
        let mut d = text(p, "description")
            .or_else(|| target.and_then(|t| text(t, "description")))
            .unwrap_or_default();
        let values = target.map(variant_docs).unwrap_or_default();
        if !values.is_empty() {
            if !d.is_empty() {
                d.push_str("\n\n");
            }
            d.push_str(&values);
        }
        d
    }

    /// The def a property refers to (through an Option's anyOf).
    fn target<'v>(&'v self, p: &'v Value) -> Option<&'v Value> {
        if let Some(r) = p.get("$ref").and_then(Value::as_str) {
            return self.def(r).map(|(_, d)| d);
        }
        let alts = p.get("anyOf").and_then(Value::as_array)?;
        if alts.len() != 2
            || !alts
                .iter()
                .any(|a| a.get("type").and_then(Value::as_str) == Some("null"))
        {
            return None;
        }
        alts.iter()
            .find_map(|x| x.get("$ref").and_then(Value::as_str))
            .and_then(|r| self.def(r))
            .map(|(_, d)| d)
    }

    /// (Nix type, nullable): the outer `null` is left to `o.opt`.
    fn ty(&self, v: &Value, ind: usize) -> (String, bool) {
        let Some(m) = v.as_object() else {
            return ("t.anything".into(), false);
        };
        if let Some(r) = m.get("$ref").and_then(Value::as_str) {
            return match self.def(r) {
                Some((name, _)) => (format!("d.{}", ident(name)), false),
                None => ("t.anything".into(), false),
            };
        }
        for key in ["anyOf", "oneOf"] {
            if let Some(alts) = m.get(key).and_then(Value::as_array) {
                return self.alternatives(alts, ind);
            }
        }
        if let Some(all) = m.get("allOf").and_then(Value::as_array)
            && all.len() == 1
        {
            return self.ty(&all[0], ind);
        }
        if let Some(vals) = scalars(v) {
            return (format!("t.enum [ {} ]", vals.join(" ")), false);
        }
        let (kind, nullable) = match m.get("type") {
            Some(Value::String(s)) => (s.as_str(), false),
            Some(Value::Array(a)) => {
                let rest: Vec<&str> = a
                    .iter()
                    .filter_map(Value::as_str)
                    .filter(|s| *s != "null")
                    .collect();
                (
                    if rest.len() == 1 { rest[0] } else { "" },
                    rest.len() < a.len(),
                )
            }
            _ if m.contains_key("properties") => ("object", false),
            _ => ("", false),
        };
        let ty = match kind {
            "boolean" => "t.bool".into(),
            "string" => "t.str".into(),
            "integer" => int(m),
            "number" => match (m.get("minimum"), m.get("maximum")) {
                (Some(a), Some(b)) => format!("(t.numbers.between {} {})", literal(a), literal(b)),
                _ => "t.number".into(),
            },
            "array" => {
                let items = m
                    .get("items")
                    .map(|i| self.ty(i, ind))
                    .unwrap_or(("t.anything".into(), false));
                format!("(t.listOf {})", null_or(items))
            }
            "object" => {
                if m.contains_key("properties") {
                    format!("(t.submodule {{ options = {}; }})", self.options(v, ind))
                } else if let Some(ap) = m.get("additionalProperties").filter(|a| a.is_object()) {
                    format!("(t.attrsOf {})", null_or(self.ty(ap, ind)))
                } else if let Some(pp) = m
                    .get("patternProperties")
                    .and_then(|p| p.as_object())
                    .filter(|p| p.len() == 1)
                {
                    // Keys with a pattern (mode names): the values' type.
                    let v = pp.values().next().expect("one pattern");
                    format!("(t.attrsOf {})", null_or(self.ty(v, ind)))
                } else {
                    "(t.attrsOf t.anything)".into()
                }
            }
            _ => "t.anything".into(),
        };
        (ty, nullable)
    }

    /// anyOf / oneOf: an enum when every branch is a value, else oneOf.
    fn alternatives(&self, alts: &[Value], ind: usize) -> (String, bool) {
        let is_null = |a: &Value| a.get("type").and_then(Value::as_str) == Some("null");
        let nullable = alts.iter().any(is_null);
        let rest: Vec<&Value> = alts.iter().filter(|a| !is_null(a)).collect();
        let vals: Option<Vec<String>> = rest
            .iter()
            .map(|a| scalars(a))
            .collect::<Option<Vec<_>>>()
            .map(|v| v.concat());
        if let Some(vals) = vals.filter(|v| !v.is_empty()) {
            return (format!("t.enum [ {} ]", vals.join(" ")), nullable);
        }
        if rest.len() == 1 {
            let (t, n) = self.ty(rest[0], ind);
            return (t, n || nullable);
        }
        let tys: Vec<String> = rest.iter().map(|a| null_or(self.ty(a, ind))).collect();
        (format!("(t.oneOf [ {} ])", tys.join(" ")), nullable)
    }
}

/// `t.nullOr x` when nullable (inside lists and maps).
fn null_or((t, n): (String, bool)) -> String {
    if n { format!("(t.nullOr {t})") } else { t }
}

fn int(m: &Map<String, Value>) -> String {
    let (lo, hi) = match m.get("format").and_then(Value::as_str) {
        Some("uint8") => (Some(0), Some(255)),
        Some("uint16") => (Some(0), Some(65535)),
        Some("uint32") => (Some(0), Some(4294967295)),
        Some("int8") => (Some(-128), Some(127)),
        Some("int16") => (Some(-32768), Some(32767)),
        Some("int32") => (Some(-2147483648), Some(2147483647)),
        Some("uint64" | "uint") => (Some(0), None),
        _ => (None, None),
    };
    let lo = m.get("minimum").and_then(Value::as_i64).or(lo);
    let hi = m.get("maximum").and_then(Value::as_i64).or(hi);
    match (lo, hi) {
        (Some(0), Some(255)) => "t.ints.u8".into(),
        (Some(0), Some(65535)) => "t.ints.u16".into(),
        (Some(0), Some(4294967295)) => "t.ints.u32".into(),
        (Some(-2147483648), Some(2147483647)) => "t.ints.s32".into(),
        (Some(a), Some(b)) => format!(
            "(t.ints.between {} {})",
            neg(a.to_string()),
            neg(b.to_string())
        ),
        (Some(0), None) => "t.ints.unsigned".into(),
        (Some(a), None) => format!("(t.addCheck t.int (x: x >= {}))", neg(a.to_string())),
        _ => "t.int".into(),
    }
}

/// The values of an `enum` or `const` schema, as Nix literals.
fn scalars(v: &Value) -> Option<Vec<String>> {
    if let Some(c) = v.get("const") {
        return Some(vec![literal(c)]);
    }
    let e = v.get("enum")?.as_array()?;
    Some(e.iter().map(literal).collect())
}

/// "- `x`: doc" for every documented value of an enum def.
fn variant_docs(def: &Value) -> String {
    let Some(alts) = def.get("oneOf").and_then(Value::as_array) else {
        return String::new();
    };
    let mut lines = Vec::new();
    for a in alts {
        let Some(vals) = scalars(a) else { continue };
        let doc = text(a, "description")
            .unwrap_or_default()
            .replace('\n', " ");
        for v in vals {
            let v = v.trim_matches('"');
            lines.push(if doc.is_empty() {
                format!("- `{v}`")
            } else {
                format!("- `{v}`: {doc}")
            });
        }
    }
    lines.join("\n")
}

fn text(v: &Value, key: &str) -> Option<String> {
    v.get(key).and_then(Value::as_str).map(str::to_string)
}

/// A Nix attribute name, quoted unless plain.
fn ident(name: &str) -> String {
    let plain = name
        .chars()
        .next()
        .is_some_and(|c| c.is_ascii_alphabetic() || c == '_')
        && name
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-' || c == '\'');
    if plain
        && !matches!(
            name,
            "if" | "then" | "else" | "let" | "in" | "with" | "rec" | "inherit" | "assert" | "or"
        )
    {
        name.to_string()
    } else {
        string(name)
    }
}

/// A Nix string literal.
fn string(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 2);
    out.push('"');
    let mut chars = s.chars().peekable();
    while let Some(c) = chars.next() {
        match c {
            '\\' => out.push_str("\\\\"),
            '"' => out.push_str("\\\""),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            '$' if chars.peek() == Some(&'{') => out.push_str("\\$"),
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

/// A negative number in parentheses (`f -1` would subtract).
fn neg(s: String) -> String {
    if s.starts_with('-') {
        format!("({s})")
    } else {
        s
    }
}

/// A JSON value as a Nix literal.
fn literal(v: &Value) -> String {
    match v {
        Value::Null => "null".into(),
        Value::Bool(b) => b.to_string(),
        Value::Number(n) => neg(match (n.as_i64(), n.as_f64()) {
            (Some(i), _) => i.to_string(),
            (None, Some(f)) if f.fract() == 0.0 && f.abs() < 1e15 => format!("{f:.1}"),
            (None, Some(f)) => f.to_string(),
            _ => n.to_string(),
        }),
        Value::String(s) => string(s),
        Value::Array(a) if a.is_empty() => "[ ]".into(),
        Value::Array(a) => format!(
            "[ {} ]",
            a.iter().map(literal).collect::<Vec<_>>().join(" ")
        ),
        Value::Object(m) if m.is_empty() => "{ }".into(),
        Value::Object(m) => {
            let items: Vec<String> = m
                .iter()
                .map(|(k, x)| format!("{} = {};", ident(k), literal(x)))
                .collect();
            format!("{{ {} }}", items.join(" "))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn scalars_strings_and_names() {
        assert_eq!(string("a \"b\" ${c}\n"), "\"a \\\"b\\\" \\${c}\\n\"");
        assert_eq!(ident("look"), "look");
        assert_eq!(ident("follow-x"), "follow-x");
        assert_eq!(ident("DP-3"), "DP-3");
        assert_eq!(ident("1x"), "\"1x\"");
        assert_eq!(ident("in"), "\"in\"");
        assert_eq!(literal(&json!(0.6)), "0.6");
        assert_eq!(literal(&json!(1.0)), "1.0");
        assert_eq!(literal(&json!(-2)), "(-2)");
        assert_eq!(literal(&json!({"a": [1, "x"]})), "{ a = [ 1 \"x\" ]; }");
    }

    #[test]
    fn types_from_a_schema() {
        let root = json!({
            "type": "object",
            "properties": {
                "look": { "$ref": "#/$defs/Look", "default": "tiles", "description": "The look." },
                "size": { "type": "integer", "format": "uint32", "minimum": 160, "maximum": 1200, "default": 320 },
                "rate": { "type": "integer", "format": "uint32", "minimum": 0 },
                "dirs": { "type": "array", "items": { "type": "string" } },
                "name": { "type": ["string", "null"] },
                "accounts": { "type": "array", "items": { "$ref": "#/$defs/Account" } },
                "icons": { "type": "object", "additionalProperties": { "type": "string" } },
                "after": { "anyOf": [ { "$ref": "#/$defs/Look" }, { "type": "array", "items": { "type": "boolean" } } ] }
            },
            "$defs": {
                "Look": { "oneOf": [
                    { "const": "tiles", "type": "string", "description": "Tiles." },
                    { "enum": ["hero", "minimal"], "type": "string" }
                ]},
                "Account": { "type": "object", "required": ["url"], "properties": { "url": { "type": "string" } } },
                "Unused": { "type": "string" }
            }
        });
        let n = render_schema(&root);
        assert!(
            n.contains("d.Look = t.enum [ \"tiles\" \"hero\" \"minimal\" ];"),
            "{n}"
        );
        assert!(
            n.contains("d.Account = t.submodule { options = {\n    url = o.req { type = t.str; };"),
            "{n}"
        );
        assert!(!n.contains("Unused"), "{n}");
        assert!(n.contains("look = o.opt { type = d.Look; description = \"The look.\\n\\n- `tiles`: Tiles.\\n- `hero`\\n- `minimal`\"; rust = \"tiles\"; };"), "{n}");
        assert!(
            n.contains("size = o.opt { type = (t.ints.between 160 1200); rust = 320; };"),
            "{n}"
        );
        assert!(n.contains("rate = o.opt { type = t.ints.u32; };"), "{n}");
        assert!(
            n.contains("dirs = o.opt { type = (t.listOf t.str); };"),
            "{n}"
        );
        assert!(n.contains("name = o.opt { type = t.str; };"), "{n}");
        assert!(
            n.contains("accounts = o.opt { type = (t.listOf d.Account); };"),
            "{n}"
        );
        assert!(
            n.contains("icons = o.opt { type = (t.attrsOf t.str); };"),
            "{n}"
        );
        assert!(
            n.contains("after = o.opt { type = (t.oneOf [ d.Look (t.listOf t.bool) ]); };"),
            "{n}"
        );
    }
}
