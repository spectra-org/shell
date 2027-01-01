//! A contract's fakes: a named scenario's state, and per command what it
//! answers, how the state changes and which event it sends. The same files
//! feed the Rust fake provider (`spectra-contracts-test`) and the generated
//! QML fakes (`shell/contracts/fakes/`, the gallery's `fake:` scenarios).

use std::collections::BTreeMap;

use serde::Deserialize;
use serde_json::Value;
use spectra_router::Outcome;

/// A string `"asset:<file>"` in a fake is that file of the contract's
/// `fakes/` assets (e.g. an icon), as a data URL.
const ASSET: &str = "asset:";

#[derive(Clone, Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Scenario {
    #[serde(skip)]
    pub name: String,
    pub about: String,
    pub state: Value,
    /// By command name; a command not listed answers ok and changes nothing.
    #[serde(default)]
    pub on: BTreeMap<String, Reaction>,
}

#[derive(Clone, Debug, Default, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Reaction {
    #[serde(default)]
    pub result: Option<Outcome>,
    #[serde(default)]
    pub patch: Option<Value>,
    #[serde(default)]
    pub event: Option<FakeEvent>,
}

#[derive(Clone, Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct FakeEvent {
    pub name: String,
    #[serde(default)]
    pub data: Value,
}

impl Scenario {
    /// `assets`: `(file, svg text)`, what `"asset:<file>"` strings name.
    pub fn parse(name: &str, json: &str, assets: &[(&str, &str)]) -> anyhow::Result<Scenario> {
        let mut v: Value = serde_json::from_str(json)?;
        inline_assets(&mut v, assets)?;
        let mut s: Scenario = serde_json::from_value(v)?;
        s.name = name.into();
        Ok(s)
    }

    /// What `command` does: its result, then the patch and the event.
    pub fn react(&self, command: &str) -> Reaction {
        self.on.get(command).cloned().unwrap_or_default()
    }
}

fn inline_assets(v: &mut Value, assets: &[(&str, &str)]) -> anyhow::Result<()> {
    match v {
        Value::String(s) => {
            if let Some(file) = s.strip_prefix(ASSET) {
                let (_, svg) = assets
                    .iter()
                    .find(|(f, _)| *f == file)
                    .ok_or_else(|| anyhow::anyhow!("no fake asset {file}"))?;
                *s = svg_url(svg.trim_end());
            }
        }
        Value::Array(a) => a.iter_mut().try_for_each(|v| inline_assets(v, assets))?,
        Value::Object(m) => m.values_mut().try_for_each(|v| inline_assets(v, assets))?,
        _ => {}
    }
    Ok(())
}

/// `data:image/svg+xml;utf8,` and `svg` escaped as JavaScript's
/// `encodeURIComponent` does (what QML's Image reads).
fn svg_url(svg: &str) -> String {
    let mut out = String::from("data:image/svg+xml;utf8,");
    for b in svg.bytes() {
        if b.is_ascii_alphanumeric() || b"-_.!~*'()".contains(&b) {
            out.push(b as char);
        } else {
            out.push_str(&format!("%{b:02X}"));
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn an_asset_becomes_a_data_url() {
        let json = r#"{"about": "", "state": {"icons": ["asset:dot.svg", "x"]}}"#;
        let svg = "<svg a=\"1\"/>\n";
        let s = Scenario::parse("t", json, &[("dot.svg", svg)]).unwrap();
        assert_eq!(
            s.state["icons"][0],
            "data:image/svg+xml;utf8,%3Csvg%20a%3D%221%22%2F%3E"
        );
        assert_eq!(s.state["icons"][1], "x");
        assert!(Scenario::parse("t", json, &[]).is_err());
    }
}
