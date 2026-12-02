//! The shipped modes (127): TOML of `[modes.<name>]` tables, the same types
//! as the config's.

use serde_json::Value;

/// Every preset, in the order they are defined (equal priority: later wins).
pub const NAMES: [&str; 3] = ["gaming", "sharing", "locked"];

fn text(name: &str) -> Option<&'static str> {
    Some(match name {
        "gaming" => include_str!("../presets/gaming.toml"),
        "sharing" => include_str!("../presets/sharing.toml"),
        "locked" => include_str!("../presets/locked.toml"),
        _ => return None,
    })
}

/// The modes of preset `name` (mode name, its table); `None` if there is none.
pub fn get(name: &str) -> Option<Vec<(String, Value)>> {
    let t: toml::Table = toml::from_str(text(name)?).expect("a preset parses");
    let modes = t.get("modes")?.as_table()?;
    // The preset's own mode first, its helpers after.
    let mut out: Vec<(String, Value)> = modes
        .iter()
        .map(|(k, v)| {
            (
                k.clone(),
                serde_json::to_value(v).expect("a preset is JSON"),
            )
        })
        .collect();
    out.sort_by_key(|(k, _)| k != name);
    Some(out)
}

/// The sharing preset's `[items.<name>]` (130): label, icon, hides, keys.
pub fn items() -> Option<serde_json::Map<String, Value>> {
    let t: toml::Table = toml::from_str(text("sharing")?).expect("a preset parses");
    match serde_json::to_value(t.get("items")?).ok()? {
        Value::Object(m) => Some(m),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn every_preset_is_modes() {
        for n in super::NAMES {
            let modes = super::get(n).unwrap();
            assert_eq!(modes[0].0, n);
            for (_, v) in modes {
                serde_json::from_value::<crate::model::ModeDef>(v).unwrap();
            }
        }
        let s: Vec<_> = super::get("sharing")
            .unwrap()
            .into_iter()
            .map(|m| m.0)
            .collect();
        assert_eq!(s, ["sharing", "privacy", "share-override", "share-window"]);
        let items = super::items().unwrap();
        for i in crate::model::ShareItem::ALL {
            assert!(items[i.name()]["keys"].is_array(), "{}", i.name());
        }
        assert!(super::get("nope").is_none());
    }
}
