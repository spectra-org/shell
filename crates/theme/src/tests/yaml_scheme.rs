//! `scheme` as a path to a base16 YAML (the file Stylix is seeded with).

use super::*;

const LATTE: &str = "system: \"base16\"\nname: \"Catppuccin Latte\"\nvariant: \"light\"\npalette:\n\
  base00: \"#eff1f5\"\n  base01: \"#ccd0da\"\n  base02: \"#bcc0cc\"\n  base03: \"#9ca0b0\"\n\
  base04: \"#6c6f85\"\n  base05: \"#4c4f69\"\n  base06: \"#dc8a78\"\n  base07: \"#7287fd\"\n\
  base08: \"#d20f39\"\n  base09: \"#fe640b\"\n  base0A: \"#df8e1d\"\n  base0B: \"#40a02b\"\n\
  base0C: \"#179299\"\n  base0D: \"#1e66f5\"\n  base0E: \"#8839ef\"\n  base0F: \"#dd7878\"\n";

#[test]
fn the_role_lists_agree_with_the_kit() {
    assert_eq!(spectra_theme_file::scheme_yaml::ROLES, THEME_ROLES);
}

#[test]
fn a_path_is_a_valid_scheme() {
    for ok in [
        "/nix/store/x-base16/catppuccin-latte.yaml",
        "~/themes/a b.yml",
    ] {
        scheme_named(ok).validate().unwrap();
    }
    for bad in ["~", "~x/a.yaml", "rel/a.yaml"] {
        assert!(scheme_named(bad).validate().is_err(), "{bad}");
    }
}

#[test]
fn a_yaml_path_gives_roles_mode_and_its_own_base16() {
    let d = tempfile::tempdir().unwrap();
    let p = d.path().join("latte.yaml");
    std::fs::write(&p, LATTE).unwrap();
    let path = p.to_str().unwrap();
    let (t, w) = resolve(path, None);
    assert!(w.is_none(), "{w:?}");
    assert_eq!(t.scheme, path);
    assert_eq!(t.mode, ThemeMode::Light);
    assert_eq!(t.colours["primary"], "#1e66f5");
    assert_eq!(t.colours["surface"], "#eff1f5");
    for role in THEME_ROLES {
        assert!(t.colours.contains_key(role), "{role}");
    }
    let json: serde_json::Value =
        serde_json::from_str(&theme_file_json(&t, &LookInfo::default(), true, None)).unwrap();
    assert_eq!(json["mode"], "light");
    assert_eq!(json["base16"]["base0F"], "#dd7878", "the file's own block");
}

#[test]
fn a_home_path_is_expanded() {
    let d = tempfile::tempdir().unwrap();
    std::fs::write(d.path().join("latte.yaml"), LATTE).unwrap();
    let (t, w) = crate::resolve_with_home("~/latte.yaml", None, Some(d.path()));
    assert!(w.is_none(), "{w:?}");
    assert_eq!(t.mode, ThemeMode::Light);
}

#[test]
fn a_missing_or_bad_yaml_warns_and_falls_back() {
    let d = tempfile::tempdir().unwrap();
    let bad = d.path().join("bad.yaml");
    std::fs::write(&bad, "name: x\nbase00: \"#000000\"\n").unwrap();
    for p in [bad, d.path().join("missing.yaml")] {
        let (t, w) = resolve(p.to_str().unwrap(), None);
        assert_eq!(t, ThemeInfo::default());
        let w = w.unwrap();
        assert!(
            w.starts_with("theme: ") && w.contains(SHIPPED_SCHEME),
            "{w}"
        );
    }
}
