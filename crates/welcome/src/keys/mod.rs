//! The keys step (KB2): Spectra's globals and which of them Hyprland seems
//! not to bind, with the Lua line to copy for each.

mod globals;
pub use globals::{GLOBALS, Global};

#[cfg(test)]
mod generate;

use spectra_core::model::{BoundGlobals, WelcomeKey, WelcomeKeys};

/// Bound by `programs.spectra.hyprland.superTap` with flags of their own;
/// a plain line would be wrong, so the step leaves them out.
const NOT_LISTED: &[&str] = &["launcher_tap_down", "launcher_tap", "launcher_interrupt"];

/// The Lua line for `g`; the description makes the bind readable in
/// `j/binds` (0.57 shows a Lua global's target nowhere else).
pub fn line(name: &str, key: Option<&str>, opts: Option<&str>) -> String {
    let more = opts.map(|o| format!(", {o}")).unwrap_or_default();
    format!(
        "hl.bind(\"{}\", hl.dsp.global(\"spectra:{name}\"), {{ description = \"spectra:{name}\"{more} }})",
        key.unwrap_or("<key>")
    )
}

/// The step's keys from what Hyprland binds; `None`: `j/binds` failed.
pub fn step(bound: Option<&BoundGlobals>) -> WelcomeKeys {
    let listed = GLOBALS.iter().filter(|g| !NOT_LISTED.contains(&g.name));
    let Some(b) = bound else {
        return WelcomeKeys::default();
    };
    let (on, off): (Vec<_>, Vec<_>) = listed.partition(|g| b.names.iter().any(|n| n == g.name));
    WelcomeKeys {
        read: true,
        bound: on.len() as u32,
        unbound: off
            .into_iter()
            .map(|g| WelcomeKey {
                name: g.name.into(),
                label: g.label.into(),
                key: g.key.map(Into::into),
                line: line(g.name, g.key, g.opts),
            })
            .collect(),
        opaque: b.opaque,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn unbound_globals_with_their_lines() {
        let b = BoundGlobals {
            names: vec!["history".into(), "launcher".into()],
            opaque: 2,
        };
        let k = step(Some(&b));
        assert!(k.read);
        assert_eq!(k.bound, 2);
        assert_eq!(k.opaque, 2);
        assert!(k.unbound.iter().all(|u| u.name != "history"));
        assert!(
            k.unbound
                .iter()
                .all(|u| !u.name.starts_with("launcher_tap"))
        );
        let lock = k.unbound.iter().find(|u| u.name == "lock").unwrap();
        assert_eq!(
            lock.line,
            format!(
                "hl.bind(\"{}\", hl.dsp.global(\"spectra:lock\"), {{ description = \"spectra:lock\" }})",
                lock.key.as_deref().unwrap_or("<key>")
            )
        );
    }

    #[test]
    fn the_volume_line_keeps_its_flags() {
        let k = step(Some(&BoundGlobals::default()));
        let v = k.unbound.iter().find(|u| u.name == "volume_up").unwrap();
        assert_eq!(
            v.line,
            "hl.bind(\"XF86AudioRaiseVolume\", hl.dsp.global(\"spectra:volume_up\"), { description = \"spectra:volume_up\", locked = true, repeating = true })"
        );
    }

    #[test]
    fn no_binds_read_lists_nothing() {
        let k = step(None);
        assert!(!k.read);
        assert!(k.unbound.is_empty());
    }

    #[test]
    fn a_global_without_a_suggested_key_gets_a_placeholder() {
        assert_eq!(
            line("calendar", None, None),
            "hl.bind(\"<key>\", hl.dsp.global(\"spectra:calendar\"), { description = \"spectra:calendar\" })"
        );
    }
}
