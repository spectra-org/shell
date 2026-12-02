//! Light JSON schemes: the shipped Catppuccin Latte and a scheme file's
//! optional `mode`.

use super::*;

#[test]
fn latte_is_shipped_and_light() {
    let (t, w) = resolve("catppuccin-latte", None);
    assert!(w.is_none(), "{w:?}");
    assert_eq!(t.scheme, "catppuccin-latte");
    assert_eq!(t.mode, ThemeMode::Light);
    assert_eq!(t.colours["primary"], "#1e66f5");
    assert_eq!(t.colours.len(), 28 + PALETTE_ROLES.len());
    scheme_named("catppuccin-latte").validate().unwrap();
}

#[test]
fn latte_has_its_own_base16() {
    let (t, _) = resolve("catppuccin-latte", None);
    let b = crate::base16::for_scheme(&t, None);
    assert_eq!(b["base00"], "#eff1f5");
    assert_eq!(b["base05"], "#4c4f69");
}

#[test]
fn a_scheme_file_may_say_it_is_light() {
    let d = tempfile::tempdir().unwrap();
    let mut c = shipped();
    c.insert("mode".into(), "light".into());
    write_scheme(d.path(), "mine", &c);
    let (t, w) = resolve("mine", Some(d.path()));
    assert!(w.is_none(), "{w:?}");
    assert_eq!(t.mode, ThemeMode::Light);
    assert!(!t.colours.contains_key("mode"));
    c.insert("mode".into(), "dark".into());
    write_scheme(d.path(), "mine", &c);
    assert_eq!(resolve("mine", Some(d.path())).0.mode, ThemeMode::Dark);
}

#[test]
fn an_unknown_mode_falls_back_with_warning() {
    let d = tempfile::tempdir().unwrap();
    let mut c = shipped();
    c.insert("mode".into(), "dim".into());
    write_scheme(d.path(), "mine", &c);
    let (t, w) = resolve("mine", Some(d.path()));
    assert_eq!(t, ThemeInfo::default());
    assert!(w.unwrap().contains("dim"));
}
