//! Which `spectra:*` globals Hyprland binds, from `j/binds`; only those
//! names leave this file, nothing else of a bind.
//!
//! The classic config shows a global as dispatcher `global`, arg
//! `spectra:<name>`. 0.57's Lua config shows dispatcher
//! `HL.Dispatcher(global)` and a Lua reference as arg, so the target is
//! readable only from a `description = "spectra:<name>"` on the bind; one
//! without it counts as opaque.

use serde::Deserialize;
use spectra_core::model::BoundGlobals;

#[derive(Deserialize)]
struct Bind {
    #[serde(default)]
    dispatcher: String,
    #[serde(default)]
    arg: String,
    #[serde(default)]
    description: String,
}

/// `name` from `spectra:name` (one word, as the QML names are).
fn spectra_name(s: &str) -> Option<String> {
    let n = s.trim().strip_prefix("spectra:")?;
    let ok = !n.is_empty() && n.chars().all(|c| c.is_ascii_alphanumeric() || c == '_');
    ok.then(|| n.to_string())
}

pub fn bound_globals(json: &str) -> anyhow::Result<BoundGlobals> {
    let binds: Vec<Bind> = serde_json::from_str(json)?;
    let mut out = BoundGlobals::default();
    for b in binds {
        let name = match b.dispatcher.as_str() {
            "global" => spectra_name(&b.arg),
            "HL.Dispatcher(global)" => {
                let n = spectra_name(&b.description);
                if n.is_none() && b.description.is_empty() {
                    out.opaque += 1;
                }
                n
            }
            _ => None,
        };
        if let Some(n) = name
            && !out.names.contains(&n)
        {
            out.names.push(n);
        }
    }
    out.names.sort();
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    // As 0.57.1 answers on a nested instance (Lua config).
    const LUA: &str = r#"[
      {"modmask":64,"submap":"","key":"N","description":"","has_description":false,
       "dispatcher":"HL.Dispatcher(global)","arg":"6"},
      {"modmask":65,"submap":"","key":"L","description":"spectra:lock","has_description":true,
       "dispatcher":"HL.Dispatcher(global)","arg":"9"},
      {"modmask":64,"submap":"","key":"RETURN","description":"","dispatcher":"HL.Dispatcher(exec_cmd)","arg":"12"},
      {"modmask":0,"submap":"resize","key":"H","description":"spectra:history",
       "dispatcher":"HL.Dispatcher(global)","arg":"15"},
      {"modmask":64,"submap":"","key":"T","description":"","dispatcher":"function: 0x5c3c4309fa40","arg":"18"},
      {"modmask":64,"submap":"","key":"G","description":"Open my thing",
       "dispatcher":"HL.Dispatcher(global)","arg":"21"}
    ]"#;

    #[test]
    fn lua_binds_are_read_from_their_description() {
        let b = bound_globals(LUA).unwrap();
        assert_eq!(b.names, ["history", "lock"]);
        // The bind without a description; one with another text is not ours.
        assert_eq!(b.opaque, 1);
    }

    #[test]
    fn classic_binds_carry_the_name_in_arg() {
        let j = r#"[{"dispatcher":"global","arg":"spectra:launcher"},
                    {"dispatcher":"global","arg":"caelestia:launcher"},
                    {"dispatcher":"global","arg":"spectra:launcher"},
                    {"dispatcher":"exec","arg":"spectra:history"}]"#;
        let b = bound_globals(j).unwrap();
        assert_eq!(b.names, ["launcher"]);
        assert_eq!(b.opaque, 0);
    }

    #[test]
    fn odd_names_and_bad_json() {
        let j = r#"[{"dispatcher":"global","arg":"spectra:"},
                    {"dispatcher":"global","arg":"spectra:a b"}]"#;
        assert!(bound_globals(j).unwrap().names.is_empty());
        assert!(bound_globals("garbage").is_err());
    }
}
