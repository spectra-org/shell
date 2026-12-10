use crate::Config;

fn parse(s: &str) -> Config {
    toml::from_str(s).unwrap()
}

#[test]
fn defaults() {
    let c = parse("");
    assert!(c.enable);
    assert_eq!(c.signed_in_timeout_min, 10);
    assert!(c.extra.is_empty());
    c.validate().unwrap();
}

#[test]
fn extra_checks_parse() {
    let c = parse(
        "enable = false\n[[extra]]\nname = \"Tailscale is up\"\ncheck = [\"tailscale\", \"status\"]\nfix = \"sudo tailscale up\"\nhelp = \"https://tailscale.com/kb/1080/cli\"\n[[extra]]\nname = \"sops age key\"\ncheck = [\"test\", \"-r\", \"/home/me/.config/sops/age/keys.txt\"]\n",
    );
    assert!(!c.enable);
    assert_eq!(c.extra.len(), 2);
    assert_eq!(c.extra[0].check, ["tailscale", "status"]);
    assert_eq!(c.extra[1].fix, None);
    c.validate().unwrap();
}

#[test]
fn bad_extras_are_refused() {
    for (s, want) in [
        (
            "[[extra]]\nname = \"\"\ncheck = [\"true\"]\n",
            "name is empty",
        ),
        ("[[extra]]\nname = \"x\"\ncheck = []\n", "needs a command"),
        (
            "[[extra]]\nname = \"x\"\ncheck = [\"true\"]\nhelp = \"http://x\"\n",
            "https",
        ),
        ("signed_in_timeout_min = 2000\n", "0-1440"),
    ] {
        let e = parse(s).validate().unwrap_err().to_string();
        assert!(e.contains(want), "{s}: {e}");
    }
    // A shell string is not an argv.
    assert!(toml::from_str::<Config>("[[extra]]\nname = \"x\"\ncheck = \"true\"\n").is_err());
}
