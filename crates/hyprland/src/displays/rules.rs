//! Display settings as Hyprland's Lua: `hl.monitor` rules for `eval`, the
//! kept file and the exports. Every rule names every field Spectra sets:
//! Hyprland merges a rule into the earlier ones field by field (nested
//! 0.57.2), so a left-out field would keep an old value.

use spectra_core::model::{Output, OutputSetting, Vrr};

use crate::lid::lua;

/// A number as Lua and Hyprland read it: no trailing zeros.
fn num(v: f64) -> String {
    let s = format!("{v:.4}");
    s.trim_end_matches('0').trim_end_matches('.').to_string()
}

/// The fields of a rule after `output`, as `(key, Lua value)`.
fn fields(s: &OutputSetting) -> Vec<(&'static str, String)> {
    if !s.enabled {
        return vec![("disabled", "true".into())];
    }
    let m = &s.mode;
    vec![
        ("disabled", "false".into()),
        (
            "mode",
            lua(&format!("{}x{}@{}", m.width, m.height, num(m.refresh))),
        ),
        ("position", lua(&format!("{}x{}", s.x, s.y))),
        ("scale", num(s.scale)),
        ("transform", s.transform.to_string()),
        // "" clears a mirror; left out, an old one stays.
        ("mirror", lua(s.mirror.as_deref().unwrap_or(""))),
        (
            "vrr",
            match s.vrr {
                Vrr::Off => "0",
                Vrr::On => "1",
                Vrr::Fullscreen => "2",
            }
            .into(),
        ),
        ("bitdepth", if s.ten_bit { "10" } else { "8" }.into()),
    ]
}

/// `hl.monitor({ output = …, … })` for the output named `key`.
pub fn rule(key: &str, s: &OutputSetting) -> String {
    let body: Vec<String> = fields(s)
        .into_iter()
        .map(|(k, v)| format!("{k} = {v}"))
        .collect();
    format!(
        "hl.monitor({{ output = {}, {} }})",
        lua(key),
        body.join(", ")
    )
}

/// The key a kept rule uses: `desc:<description>` when Hyprland knows a
/// description no other output shares (an empty `desc:` matches every
/// output), else the connector.
pub fn stable_key(conn: &str, outputs: &[Output]) -> String {
    let Some(o) = outputs.iter().find(|o| o.name() == conn) else {
        return conn.to_string();
    };
    let d = &o.description;
    if !d.is_empty() && outputs.iter().filter(|x| x.description == *d).count() == 1 {
        format!("desc:{d}")
    } else {
        conn.to_string()
    }
}

/// The order to apply in: outputs that stay on first, mirrors next, the
/// ones going off last, so a monitor is always left on.
pub fn ordered(settings: &[OutputSetting]) -> Vec<&OutputSetting> {
    let mut v: Vec<&OutputSetting> = settings.iter().collect();
    v.sort_by_key(|s| match (s.enabled, s.mirror.is_some()) {
        (true, false) => 0,
        (true, true) => 1,
        (false, _) => 2,
    });
    v
}

/// The global the kept file sets, so `eval` can tell it was loaded.
pub const LOADED: &str = "spectra_displays";

/// The kept file: the rules by stable key.
pub fn file(settings: &[OutputSetting], outputs: &[Output]) -> String {
    let mut out = String::from(
        "-- Spectra's display layout (182), written by the daemon; change it in\n\
         -- Settings > Displays or with `spectra displays`. Loaded by your\n\
         -- hyprland.lua after its own monitor rules (later rules win).\n",
    );
    out.push_str(&format!("{LOADED} = 1\n"));
    out.push_str(&lua_rules(settings, outputs));
    out
}

/// The rules alone, for your own hyprland.lua.
pub fn lua_rules(settings: &[OutputSetting], outputs: &[Output]) -> String {
    ordered(settings)
        .into_iter()
        .map(|s| rule(&stable_key(&s.output, outputs), s) + "\n")
        .collect()
}

/// The rules as Nix attribute sets (a home-manager `settings.monitor`
/// list, the shape that generates `hl.monitor` calls).
pub fn nix(settings: &[OutputSetting], outputs: &[Output]) -> String {
    let mut out = String::from("[\n");
    for s in ordered(settings) {
        let key = stable_key(&s.output, outputs);
        let attrs: Vec<String> = std::iter::once(format!("output = {};", lua(&key)))
            .chain(fields(s).into_iter().map(|(k, v)| {
                let v = match v.as_str() {
                    "true" | "false" => v,
                    _ if v.starts_with('"') => v,
                    _ => format!("\"{v}\""),
                };
                format!("{k} = {v};")
            }))
            .collect();
        out.push_str(&format!("  {{ {} }}\n", attrs.join(" ")));
    }
    out.push(']');
    out
}

/// The line hyprland.lua needs, after its own monitor rules.
pub fn include_line() -> String {
    "pcall(dofile, (os.getenv(\"XDG_STATE_HOME\") or (os.getenv(\"HOME\") .. \"/.local/state\")) .. \"/spectra/displays.lua\")".into()
}

#[cfg(test)]
#[path = "rules_tests.rs"]
mod tests;
