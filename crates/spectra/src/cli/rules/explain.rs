//! `spectra rules explain` as text: each mode with what it sets (and
//! whether that is in force now), the rules with their file, the settings
//! and who sets them, the last firings.

use std::fmt::Write;

use serde_json::Value;

fn s(v: &Value) -> &str {
    v.as_str().unwrap_or("")
}

/// A condition's next flip: `off at 11:00`, `on wed 00:00`.
fn flip(f: &Value) -> String {
    let to = if f["on"] == true { "on" } else { "off" };
    match f["day"].as_str() {
        Some(d) => format!("{to} {d} {}", s(&f["at"])),
        None => format!("{to} at {}", s(&f["at"])),
    }
}

pub(super) fn render(v: &Value) -> String {
    let mut o = String::new();
    if v["next_change"].is_object() {
        let n = &v["next_change"];
        let _ = writeln!(o, "next change: {} {}", s(&n["mode"]), flip(n));
    }
    for m in v["modes"].as_array().into_iter().flatten() {
        let on = if m["on"] == true { "on " } else { "off" };
        let pending = match m["pending"].as_bool() {
            Some(to) => format!(
                "  (turning {} after its delay)",
                if to { "on" } else { "off" }
            ),
            None => String::new(),
        };
        let how = if m["manual"] == "auto" {
            "auto"
        } else {
            "by hand"
        };
        let hidden = match (m["hidden"] == true, s(&m["source"]).strip_prefix("preset ")) {
            (false, _) => String::new(),
            (true, Some(p)) => format!("  (part of {p}; not shown in the bar)"),
            (true, None) => "  (not shown in the bar)".into(),
        };
        let _ = writeln!(
            o,
            "mode {:<12} {on}  {how:<7}  [{}]{pending}{hidden}",
            s(&m["name"]),
            s(&m["source"])
        );
        // What turns it on: the hand, else its condition with each part now.
        let why = match (s(&m["manual"]), m["while"].as_str()) {
            ("on", _) => "on by hand".to_string(),
            ("off", _) => "off by hand".to_string(),
            (_, Some(w)) => format!("while {w}"),
            (_, None) => "by hand or by rules only".to_string(),
        };
        let _ = writeln!(o, "    {why}");
        if m["next"].is_object() {
            let _ = writeln!(o, "    next: {}", flip(&m["next"]));
        }
        for x in m["set"].as_array().into_iter().flatten() {
            let force = if x["in_force"] == true {
                "  in force"
            } else {
                ""
            };
            let _ = writeln!(
                o,
                "    set {} = {}  ({}){force}",
                s(&x["key"]),
                x["value"],
                s(&x["source"])
            );
            let p = &x["pick"];
            if p.is_object() {
                let next = p["next"]
                    .as_str()
                    .map(|n| format!(", next {n}"))
                    .unwrap_or_default();
                let _ = writeln!(
                    o,
                    "      picked {} at {}{next}",
                    p["value"],
                    s(&p["rolled"])
                );
            }
        }
    }
    for r in v["rules"].as_array().into_iter().flatten() {
        let off = if r["enable"] == false { "  (off)" } else { "" };
        let _ = writeln!(o, "rule {}  [{}]{off}", s(&r["name"]), s(&r["source"]));
    }
    for (k, x) in v["settings"].as_object().into_iter().flatten() {
        let by = x["by"]
            .as_str()
            .map(|m| format!("mode {m}"))
            .unwrap_or_else(|| "default".into());
        let _ = writeln!(o, "setting {k} = {}  ({by})", x["value"]);
    }
    for f in v["firings"].as_array().into_iter().flatten() {
        let cause: Vec<&str> = f["cause"]
            .as_array()
            .into_iter()
            .flatten()
            .filter_map(Value::as_str)
            .collect();
        let error = f["error"]
            .as_str()
            .map(|e| format!("  failed: {e}"))
            .unwrap_or_default();
        let _ = writeln!(
            o,
            "fired {} on {}  ({}){error}",
            s(&f["rule"]),
            s(&f["trigger"]),
            cause.join(" → ")
        );
    }
    for p in v["paused"].as_array().into_iter().flatten() {
        let _ = writeln!(o, "paused {}", s(p));
    }
    if v["share_privacy"].is_object() {
        let _ = write!(
            o,
            "share privacy: {}",
            crate::cli::privacy::render(&v["share_privacy"])
        );
    }
    for p in v["privacy"].as_array().into_iter().flatten() {
        let _ = writeln!(o, "PRIVACY WARNING: {}", s(p));
    }
    o
}

#[cfg(test)]
mod tests {
    use serde_json::json;

    #[test]
    fn modes_show_what_they_set_and_rules_their_file() {
        let v = json!({
            "modes": [
                {"name": "privacy", "on": true, "manual": "auto", "pending": null, "source": "preset sharing", "hidden": true, "while": "any(sharing.held = true, mode sharing = false)",
                 "set": [{"key": "privacy.calendar", "value": true, "source": "preset sharing", "in_force": true}]},
                {"name": "gaming", "on": false, "manual": "auto", "pending": null, "source": "preset gaming", "hidden": false, "while": "game.active = false",
                 "set": [{"key": "idle.hold", "value": true, "source": "config: idle.except_modes", "in_force": false}]},
                {"name": "meeting", "on": true, "manual": "on", "pending": null, "source": "user: /c/rules.d/mine.toml", "hidden": false, "while": "audio.capture app=vesktop = false", "set": []}
            ],
            "rules": [{"name": "obs", "source": "user: /c/rules.d/mine.toml", "enable": true}],
            "settings": {"privacy.calendar": {"value": true, "by": "privacy"}},
            "firings": [], "paused": [], "privacy": []
        });
        let want = "\
mode privacy      on   auto     [preset sharing]  (part of sharing; not shown in the bar)
    while any(sharing.held = true, mode sharing = false)
    set privacy.calendar = true  (preset sharing)  in force
mode gaming       off  auto     [preset gaming]
    while game.active = false
    set idle.hold = true  (config: idle.except_modes)
mode meeting      on   by hand  [user: /c/rules.d/mine.toml]
    on by hand
rule obs  [user: /c/rules.d/mine.toml]
setting privacy.calendar = true  (mode privacy)
";
        assert_eq!(super::render(&v), want);
    }

    #[test]
    fn modes_on_the_clock_show_their_next_change() {
        let v = json!({
            "next_change": {"mode": "morning", "at": "11:00", "day": null, "on": false},
            "modes": [
                {"name": "morning", "on": true, "manual": "auto", "pending": null, "source": "config", "hidden": true, "while": "time 06:00-11:00 = true",
                 "next": {"at": "11:00", "day": null, "on": false},
                 "set": [{"key": "wallpaper.group", "value": {"random": ["calm", "forest"], "every": "45m"}, "source": "config", "in_force": true,
                          "pick": {"value": "forest", "rolled": "09:45", "next": "10:30"}}]},
                {"name": "evening", "on": false, "manual": "auto", "pending": null, "source": "config", "hidden": true, "while": "time sunset (16:09)-06:00 = false",
                 "next": {"at": "16:09", "day": "tue", "on": true}, "set": []}
            ]
        });
        let want = "\
next change: morning off at 11:00
mode morning      on   auto     [config]  (not shown in the bar)
    while time 06:00-11:00 = true
    next: off at 11:00
    set wallpaper.group = {\"every\":\"45m\",\"random\":[\"calm\",\"forest\"]}  (config)  in force
      picked \"forest\" at 09:45, next 10:30
mode evening      off  auto     [config]  (not shown in the bar)
    while time sunset (16:09)-06:00 = false
    next: on tue 16:09
";
        assert_eq!(super::render(&v), want);
    }
}
