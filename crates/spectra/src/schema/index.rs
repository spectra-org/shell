//! The settings window's option index (178): every option of every config
//! file as one line (file, key, kind, doc, default), and which options a
//! page shows as read-only rows. Written next to the shell's QML
//! (`shell/modules/settings/options.json`) by tools/nix-options/gen, so the
//! window's search and rows name options from the Rust types, never by hand.

use std::fmt::Write;

use serde_json::{Map, Value, json};

use super::File;

/// Where the index lives, from the repo's root.
pub const PATH: &str = "shell/modules/settings/options.json";

/// The read-only rows each settings page shows: (page, label, file, key).
pub const PAGE_ROWS: &[(&str, &str, File, &str)] = &[
    (
        "fingerprints",
        "Lock screen",
        File::Spectra,
        "lock.fingerprint",
    ),
    (
        "fingerprints",
        "Passwords",
        File::Vault,
        "unlock.fingerprint.enable",
    ),
    ("devices", "Order", File::Spectra, "connect.devices"),
    ("about", "Style", File::Spectra, "look.style"),
    ("about", "Density", File::Spectra, "look.density"),
    ("about", "Theme", File::Spectra, "theme.scheme"),
    ("about", "Theme mode", File::Spectra, "theme.mode"),
    ("about", "Bar", File::Spectra, "bar.position"),
    ("about", "Bar entries", File::Spectra, "bar.entries"),
];

/// One option: a struct's fields become dotted keys; anything else (a
/// list, a map, a scalar) is one option.
#[derive(Debug, Clone, PartialEq)]
pub struct Entry {
    pub key: String,
    /// `bool`, `num`, `enum`, `str`, `list`, `map` or `any`.
    pub kind: &'static str,
    /// The doc's first paragraph on one line.
    pub doc: String,
    pub default: Value,
}

/// The home-manager option `file`'s settings are under.
pub fn nix_option(file: File) -> String {
    let name = match file {
        File::Spectra => "shell",
        f => f.name(),
    };
    format!("programs.spectra.{name}.settings")
}

/// The file's name as the user writes it by hand.
pub fn toml_file(file: File) -> String {
    match file {
        File::Spectra => "config.toml".into(),
        f => format!("{}.toml", f.name()),
    }
}

/// Every option of `file`, in key order.
pub fn entries(file: File) -> Vec<Entry> {
    entries_of(&super::json(file))
}

/// Every option of a root schema.
pub fn entries_of(root: &Value) -> Vec<Entry> {
    let empty = Map::new();
    let defs = root
        .get("$defs")
        .and_then(Value::as_object)
        .unwrap_or(&empty);
    let mut out = Vec::new();
    Walk { defs }.object(root, "", &Value::Null, &mut out, 0);
    out
}

/// The index file: `files` (each file's Nix option and TOML name), `pages`
/// (the rows each page shows), `options` (one line per option).
pub fn render() -> String {
    let mut files = Map::new();
    let mut lines = Vec::new();
    for f in File::ALL {
        files.insert(
            f.name().into(),
            json!({"nix": nix_option(f), "toml": toml_file(f)}),
        );
        let all = entries(f);
        for e in &all {
            lines.push(
                json!({"f": f.name(), "k": e.key, "t": e.kind, "d": e.doc, "v": e.default})
                    .to_string(),
            );
        }
        for (_, _, _, key) in PAGE_ROWS.iter().filter(|r| r.2 == f) {
            assert!(
                all.iter().any(|e| e.key == *key),
                "PAGE_ROWS: {key} is not an option of {}",
                f.name()
            );
        }
    }
    let mut pages = Map::new();
    for (page, label, file, key) in PAGE_ROWS {
        let rows = pages
            .entry(page.to_string())
            .or_insert_with(|| Value::Array(Vec::new()));
        if let Value::Array(a) = rows {
            a.push(json!({"l": label, "f": file.name(), "k": key}));
        }
    }
    let mut s = String::from("{\"version\":1,\n\"files\":");
    s.push_str(&Value::Object(files).to_string());
    s.push_str(",\n\"pages\":");
    s.push_str(&Value::Object(pages).to_string());
    s.push_str(",\n\"options\":[\n");
    let _ = write!(s, "{}", lines.join(",\n"));
    s.push_str("\n]}\n");
    s
}

struct Walk<'a> {
    defs: &'a Map<String, Value>,
}

impl Walk<'_> {
    fn def(&self, r: &str) -> Option<&Value> {
        self.defs.get(r.strip_prefix("#/$defs/")?)
    }

    /// The schema a property stands for: through a `$ref`, an Option's
    /// `anyOf [X, null]`, an `allOf [X]`.
    fn resolve<'v>(&'v self, p: &'v Value) -> &'v Value {
        if let Some(d) = p
            .get("$ref")
            .and_then(Value::as_str)
            .and_then(|r| self.def(r))
        {
            return self.resolve(d);
        }
        for k in ["anyOf", "allOf", "oneOf"] {
            if let Some(alts) = p.get(k).and_then(Value::as_array) {
                let real: Vec<&Value> = alts
                    .iter()
                    .filter(|a| a.get("type").and_then(Value::as_str) != Some("null"))
                    .collect();
                if real.len() == 1 && real[0].get("$ref").is_some() {
                    return self.resolve(real[0]);
                }
            }
        }
        p
    }

    fn object(&self, obj: &Value, prefix: &str, default: &Value, out: &mut Vec<Entry>, depth: u8) {
        let Some(props) = obj.get("properties").and_then(Value::as_object) else {
            return;
        };
        for (name, p) in props {
            let key = if prefix.is_empty() {
                name.clone()
            } else {
                format!("{prefix}.{name}")
            };
            let target = self.resolve(p);
            let dflt = p
                .get("default")
                .or_else(|| default.get(name))
                .cloned()
                .unwrap_or(Value::Null);
            if target.get("properties").is_some() && depth < 8 {
                self.object(target, &key, &dflt, out, depth + 1);
                continue;
            }
            let doc = text(p).or_else(|| text(target)).unwrap_or_default();
            out.push(Entry {
                key,
                kind: kind(target),
                doc,
                default: dflt,
            });
        }
    }
}

/// The description's first paragraph on one line.
fn text(v: &Value) -> Option<String> {
    let d = v.get("description")?.as_str()?;
    let first = d.split("\n\n").next().unwrap_or("").trim();
    (!first.is_empty()).then(|| first.split_whitespace().collect::<Vec<_>>().join(" "))
}

fn kind(t: &Value) -> &'static str {
    if t.get("enum").is_some() || t.get("const").is_some() {
        return "enum";
    }
    if let Some(alts) = t
        .get("oneOf")
        .or_else(|| t.get("anyOf"))
        .and_then(Value::as_array)
        && alts
            .iter()
            .all(|a| a.get("const").is_some() || a.get("enum").is_some())
    {
        return "enum";
    }
    let ty = match t.get("type") {
        Some(Value::String(s)) => s.as_str(),
        Some(Value::Array(a)) => a
            .iter()
            .filter_map(Value::as_str)
            .find(|s| *s != "null")
            .unwrap_or(""),
        _ => "",
    };
    match ty {
        "boolean" => "bool",
        "integer" | "number" => "num",
        "string" => "str",
        "array" => "list",
        "object" => "map",
        _ => "any",
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn structs_flatten_into_keys_with_their_defaults() {
        let root = json!({
            "type": "object",
            "properties": {
                "theme": {"$ref": "#/$defs/Theme", "default": {"scheme": "dynamic"}},
                "entries": {"type": "array", "description": "The entries.\n\nMore.", "default": ["a"]},
                "opt": {"anyOf": [{"$ref": "#/$defs/Mode"}, {"type": "null"}]}
            },
            "$defs": {
                "Theme": {"type": "object", "properties": {
                    "scheme": {"type": "string", "description": "The scheme\nname."},
                    "on": {"type": "boolean", "default": true}
                }},
                "Mode": {"oneOf": [{"const": "a", "description": "A"}, {"const": "b"}], "description": "A mode."}
            }
        });
        let e = entries_of(&root);
        let keys: Vec<_> = e.iter().map(|e| (e.key.as_str(), e.kind)).collect();
        assert_eq!(
            keys,
            [
                ("entries", "list"),
                ("opt", "enum"),
                ("theme.on", "bool"),
                ("theme.scheme", "str")
            ]
        );
        assert_eq!(e[0].doc, "The entries.");
        assert_eq!(e[1].doc, "A mode.");
        assert_eq!(e[3].doc, "The scheme name.");
        assert_eq!(e[3].default, json!("dynamic"));
        assert_eq!(e[2].default, json!(true));
    }

    #[test]
    fn the_page_rows_name_real_options() {
        let idx: Value = serde_json::from_str(&render()).unwrap();
        assert_eq!(
            idx["files"]["spectra"]["nix"],
            "programs.spectra.shell.settings"
        );
        assert_eq!(idx["files"]["vault"]["toml"], "vault.toml");
        let opts = idx["options"].as_array().unwrap();
        let has = |f: &str, k: &str| opts.iter().any(|o| o["f"] == f && o["k"] == k);
        assert!(has("spectra", "theme.scheme") && has("vault", "unlock.fingerprint.enable"));
        assert_eq!(idx["pages"]["about"][2]["k"], "theme.scheme");
    }
}
