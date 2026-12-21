//! A command module's `menu`: one JSON row per line,
//! `{"label", "sub", "icon", "checked", "exec"}`. The rows go to the state
//! without `exec`: the shell picks a row by its index, the daemon runs it.

use serde::Deserialize;
use spectra_core::model::MenuRow;

/// The most rows a menu shows.
pub const MAX_ROWS: usize = 50;

#[derive(Deserialize)]
struct Raw {
    label: String,
    #[serde(default)]
    sub: String,
    #[serde(default)]
    icon: String,
    #[serde(default)]
    checked: bool,
    #[serde(default)]
    exec: String,
}

/// The rows and their commands; bad lines skipped, each with a reason.
pub fn parse(out: &[String]) -> (Vec<MenuRow>, Vec<String>, Vec<String>) {
    let (mut rows, mut execs, mut bad) = (Vec::new(), Vec::new(), Vec::new());
    for l in out.iter().map(|l| l.trim()).filter(|l| !l.is_empty()) {
        match serde_json::from_str::<Raw>(l) {
            Ok(r) if rows.len() < MAX_ROWS => {
                rows.push(MenuRow {
                    label: r.label,
                    sub: r.sub,
                    icon: r.icon,
                    checked: r.checked,
                });
                execs.push(r.exec);
            }
            Ok(_) => {}
            Err(e) => bad.push(format!("menu row skipped: {e}")),
        }
    }
    (rows, execs, bad)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rows_without_exec_and_bad_lines() {
        let out = [
            r#"{"label":"home","sub":"WireGuard","checked":true,"exec":"vpn up home"}"#,
            "not json",
            r#"{"label":"work","exec":"vpn up work"}"#,
            "",
        ]
        .map(String::from);
        let (rows, execs, bad) = parse(&out);
        assert_eq!(rows.len(), 2);
        assert!(rows[0].checked && !rows[1].checked);
        assert_eq!(rows[0].sub, "WireGuard");
        assert_eq!(execs, ["vpn up home", "vpn up work"]);
        assert_eq!(bad.len(), 1);
    }
}
