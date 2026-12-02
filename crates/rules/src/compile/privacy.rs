//! What a share hides is config (127, you): the sharing preset sets the
//! privacy settings, and any change that weakens them is a loud warning
//! instead of being impossible.

use serde_json::Value;
use spectra_core::reactions::Registry;

use super::CMode;
use crate::presets;

/// Settings that protect a share: `privacy.*`, `notifications.dnd`.
pub fn is_privacy(key: &str) -> bool {
    key.starts_with("privacy.") || key == "notifications.dnd"
}

/// The sharing preset's privacy settings: (mode, key, value, priority).
fn baseline() -> Vec<(String, String, Value, i64)> {
    let mut out = Vec::new();
    for (mode, v) in presets::get("sharing").unwrap_or_default() {
        let prio = v["priority"].as_i64().unwrap_or(0);
        for (k, val) in v["set"].as_object().into_iter().flatten() {
            if is_privacy(k) {
                out.push((mode.clone(), k.clone(), val.clone(), prio));
            }
        }
    }
    out
}

fn what(reg: &Registry, key: &str) -> String {
    reg.settings
        .iter()
        .find(|s| s.key == key)
        .map(|s| format!(" ({})", s.doc))
        .unwrap_or_default()
}

pub fn check(
    presets: &[String],
    modes: &[CMode],
    reg: &Registry,
    share: Option<&super::share::Share>,
) -> Vec<String> {
    if !presets.iter().any(|p| p == "sharing") {
        return vec![
            "the sharing preset is off ([reactions] presets): a share hides nothing (notifications, lock entries, music, calendar, vault, private wallpapers)".into(),
        ];
    }
    let (mut out, covered) = share.map(super::share::warnings).unwrap_or_default();
    let base = baseline();
    // The preset's own run-time modes: warned about by [privacy.share].
    let own = |m: &CMode| [super::share::OVERRIDE, super::share::WINDOW].contains(&m.mode.name());
    for (mode, key, want, prio) in &base {
        if !reg.settings.iter().any(|s| s.key == key) {
            continue;
        }
        let left_out = covered.contains(key);
        match modes.iter().find(|m| m.mode.name() == mode) {
            None => out.push(format!(
                "modes.{mode} is left out: {key} is not held during a share{}",
                what(reg, key)
            )),
            Some(m) => match m.def.set.get(key) {
                Some(v) if v == want => {}
                None if left_out => {}
                got => out.push(format!(
                    "modes.{mode} sets {key} = {} (preset: {want}): weaker during a share{}",
                    got.map(Value::to_string).unwrap_or_else(|| "unset".into()),
                    what(reg, key)
                )),
            },
        }
        for m in modes {
            let ours = base.iter().any(|(b, ..)| b == m.mode.name());
            match m.def.set.get(key) {
                Some(v) if !ours && !own(m) && v != want && i64::from(m.def.priority) >= *prio => {
                    out.push(format!(
                        "mode {} (priority {}) sets {key} = {v}: while it is on, a share shows what the preset hides{}",
                        m.mode,
                        m.def.priority,
                        what(reg, key)
                    ))
                }
                _ => {}
            }
        }
    }
    out
}
