//! Every `monitor*` option's text names the selectors it takes (a role,
//! `desc:`, a connector); sections, counts and enum scopes are skipped.

use std::path::Path;

/// Only string-valued options (and `ShareMonitors`) hold selectors; sections,
/// counts and enums (`frame_monitors`) are not checked.
fn holds_selectors(rest: &str) -> bool {
    let ty = rest.split("description").next().unwrap_or("");
    ty.contains("t.str") || ty.contains("ShareMonitors")
}

fn names_selectors(doc: &str) -> bool {
    let d = doc.to_lowercase();
    ["role", "desc:", "selector"].iter().any(|k| d.contains(k))
}

#[test]
fn monitor_options_name_their_selector_kinds() {
    let dir = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../nix/options/generated");
    let mut bad = Vec::new();
    let mut seen = 0;
    for f in [
        "spectra", "calendar", "home", "music", "theming", "vault", "files", "connect",
    ] {
        let text = std::fs::read_to_string(dir.join(format!("{f}.nix"))).unwrap();
        for line in text.lines() {
            let Some((key, rest)) = line.trim().split_once(" = o.") else {
                continue;
            };
            if !key.contains("monitor") || !holds_selectors(rest) {
                continue;
            }
            let Some((_, doc)) = rest.split_once("description = \"") else {
                continue;
            };
            seen += 1;
            if !names_selectors(doc) {
                bad.push(format!(
                    "{f}.nix: {key}: {}",
                    doc.chars().take(80).collect::<String>()
                ));
            }
        }
    }
    assert!(seen > 5, "found only {seen} monitor options: parser broke");
    assert!(
        bad.is_empty(),
        "monitor options whose doc names no selector kind (role, desc:, ...); name them in the option's doc comment:\n{}",
        bad.join("\n")
    );
}
