//! How a running program starts: its shell line in its folder, with stdin
//! and stdout piped for the protocol.

use crate::program::Program;

/// How to start one running program.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Launch {
    pub argv: Vec<String>,
    pub env: Vec<(String, String)>,
    pub on_demand: bool,
    /// The api `plugin.toml` asks for (checked again at `hello`).
    pub api: Option<(u32, u32)>,
    /// Where it comes from, for Settings.
    pub source: String,
}

impl Launch {
    pub fn of(p: &Program, api: Option<(u32, u32)>) -> Launch {
        Launch {
            argv: vec!["sh".into(), "-c".into(), p.line(&p.cfg.exec)],
            env: p.env(),
            on_demand: p.cfg.on_demand,
            api,
            source: p.source.clone(),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::{CustomMode, CustomModule};

    #[test]
    fn a_shell_line_in_its_folder() {
        let p = Program {
            cfg: CustomModule {
                name: "vpn".into(),
                exec: "./vpn --follow".into(),
                mode: CustomMode::Running,
                on_demand: true,
                ..Default::default()
            },
            dir: Some("/s/vpn".into()),
            settings: serde_json::json!({}),
            source: "/s/vpn/plugin.toml".into(),
        };
        let l = Launch::of(&p, Some((1, 0)));
        assert_eq!(l.argv, ["sh", "-c", "cd /s/vpn && ./vpn --follow"]);
        assert!(l.on_demand);
        assert!(l.env.contains(&("SPECTRA_PLUGIN".into(), "vpn".into())));
    }
}
