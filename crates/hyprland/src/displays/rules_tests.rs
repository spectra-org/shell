use super::*;
use spectra_core::model::VideoMode;

fn out(name: &str, desc: &str) -> Output {
    Output {
        description: desc.into(),
        now: OutputSetting {
            output: name.into(),
            ..OutputSetting::default()
        },
        ..Output::default()
    }
}

fn qhd(name: &str) -> OutputSetting {
    OutputSetting {
        output: name.into(),
        mode: VideoMode {
            width: 2560,
            height: 1440,
            refresh: 179.952,
        },
        x: -2560,
        scale: 1.25,
        ..OutputSetting::default()
    }
}

#[test]
fn a_rule_names_every_field() {
    assert_eq!(
        rule("DP-2", &qhd("DP-2")),
        r#"hl.monitor({ output = "DP-2", disabled = false, mode = "2560x1440@179.952", position = "-2560x0", scale = 1.25, transform = 0, mirror = "", vrr = 0, bitdepth = 8 })"#
    );
    let off = OutputSetting {
        enabled: false,
        ..qhd("eDP-1")
    };
    assert_eq!(
        rule("eDP-1", &off),
        r#"hl.monitor({ output = "eDP-1", disabled = true })"#
    );
    let m = OutputSetting {
        mirror: Some("DP-1".into()),
        vrr: Vrr::Fullscreen,
        ten_bit: true,
        mode: VideoMode {
            width: 1920,
            height: 1080,
            refresh: 60.0,
        },
        ..qhd("HDMI-A-1")
    };
    assert!(rule("HDMI-A-1", &m).ends_with(
        r#"mode = "1920x1080@60", position = "-2560x0", scale = 1.25, transform = 0, mirror = "DP-1", vrr = 2, bitdepth = 10 })"#
    ));
}

#[test]
fn kept_rules_use_a_known_unique_description() {
    let outs = vec![
        out("DP-1", "AOC U34G2G4R3 0x1"),
        out("DP-2", "AOC CQ27G4 0x2"),
        out("DP-3", "AOC CQ27G4 0x2"),
        out("WAYLAND-1", ""),
    ];
    assert_eq!(stable_key("DP-1", &outs), "desc:AOC U34G2G4R3 0x1");
    assert_eq!(stable_key("DP-2", &outs), "DP-2", "shared description");
    assert_eq!(
        stable_key("WAYLAND-1", &outs),
        "WAYLAND-1",
        "never desc: empty"
    );
    assert_eq!(stable_key("DP-9", &outs), "DP-9");
}

#[test]
fn the_file_sets_its_marker_and_turns_outputs_off_last() {
    let outs = vec![out("eDP-1", "BOE 0x1"), out("DP-1", "Dell U2723QE X")];
    let off = OutputSetting {
        enabled: false,
        ..qhd("eDP-1")
    };
    let f = file(&[off, qhd("DP-1")], &outs);
    let lines: Vec<&str> = f.lines().filter(|l| !l.starts_with("--")).collect();
    assert_eq!(lines[0], "spectra_displays = 1");
    assert!(
        lines[1].starts_with(r#"hl.monitor({ output = "desc:Dell U2723QE X", disabled = false"#)
    );
    assert_eq!(
        lines[2],
        r#"hl.monitor({ output = "desc:BOE 0x1", disabled = true })"#
    );
}

#[test]
fn nix_export() {
    let outs = vec![out("DP-1", "")];
    assert_eq!(
        nix(&[qhd("DP-1")], &outs),
        "[\n  { output = \"DP-1\"; disabled = false; mode = \"2560x1440@179.952\"; position = \"-2560x0\"; scale = \"1.25\"; transform = \"0\"; mirror = \"\"; vrr = \"0\"; bitdepth = \"8\"; }\n]"
    );
}
