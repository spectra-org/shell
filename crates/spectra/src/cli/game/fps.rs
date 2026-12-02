//! `spectra game status`'s FPS line: where the game's FPS
//! comes from, and how to get it when there is none. The overlay shows no
//! FPS section without data, so the hint lives here.

/// How to run a game through `spectra-mangohud`, per launcher.
pub const HOW: &str =
    "  Start the game through spectra-mangohud (MangoHud, draws nothing; logs for Spectra):
    Steam: Properties > Launch options: spectra-mangohud %command%
    Lutris: game or runner > System options > Command prefix: spectra-mangohud
    Prism Launcher: Settings > Custom commands > Wrapper command: spectra-mangohud
    anything else (a .desktop Exec, a launcher): spectra-mangohud <command>
";

/// The FPS lines from the daemon's state (`stats` as JSON, or null).
pub fn format(stats: &serde_json::Value) -> String {
    if stats.is_null() || stats["session"].is_null() {
        return "FPS: no game session\n".into();
    }
    match stats["fps"]["fps"].as_f64() {
        Some(f) => format!("FPS: MangoHud ({f:.0} fps)\n"),
        None => format!("FPS: none (no MangoHud log from this game)\n{HOW}"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn source_and_hint() {
        assert_eq!(format(&json!(null)), "FPS: no game session\n");
        assert_eq!(
            format(&json!({"session": null, "fps": null})),
            "FPS: no game session\n"
        );
        let s = json!({"session": {"class": "x"}, "fps": {"fps": 143.6}});
        assert_eq!(format(&s), "FPS: MangoHud (144 fps)\n");
        let none = format(&json!({"session": {"class": "x"}, "fps": null}));
        assert!(none.starts_with("FPS: none"));
        assert!(none.contains("spectra-mangohud %command%"));
    }
}
