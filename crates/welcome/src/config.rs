//! `[welcome]`.

use anyhow::{anyhow, bail};
use serde::Deserialize;

/// `[welcome]`: the welcome on the first login (173).
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// On: it shows by itself once, on the first login without
    /// `$XDG_STATE_HOME/spectra/welcome.json`, after the first unlock and
    /// never in game or sharing mode. Off: only `spectra welcome` and the
    /// launcher row open it.
    pub enable: bool,
    /// Minutes after the login until `spectra-signed-in.target` starts
    /// anyway (with a notification) when neither the vault nor the
    /// welcome started it; 0: never.
    #[schemars(range(min = 0, max = 1440))]
    pub signed_in_timeout_min: u32,
    /// Your own checks in the checks step, e.g. Tailscale or the sops age
    /// key. They run only while the welcome is open.
    pub extra: Vec<Extra>,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            enable: true,
            signed_in_timeout_min: 10,
            extra: Vec::new(),
        }
    }
}

/// `[[welcome.extra]]`: one check of your own.
#[derive(Deserialize, Debug, Clone, PartialEq, schemars::JsonSchema)]
#[serde(deny_unknown_fields)]
pub struct Extra {
    /// What the row says (`Tailscale is up`).
    pub name: String,
    /// The command, as an argv list (no shell): exit 0 is OK. Runs with a
    /// 5 s timeout, no input; it should only read.
    pub check: Vec<String>,
    /// A line to copy that fixes it; shown, never run.
    #[serde(default)]
    pub fix: Option<String>,
    /// A help URL (https).
    #[serde(default)]
    pub help: Option<String>,
}

impl Config {
    pub fn validate(&self) -> anyhow::Result<()> {
        self.validate_inner().map_err(|e| anyhow!("welcome: {e}"))
    }

    fn validate_inner(&self) -> anyhow::Result<()> {
        if self.signed_in_timeout_min > 1440 {
            bail!("signed_in_timeout_min must be 0-1440");
        }
        if self.extra.len() > 32 {
            bail!("at most 32 extra checks");
        }
        for (i, e) in self.extra.iter().enumerate() {
            if e.name.trim().is_empty() {
                bail!("extra[{i}]: name is empty");
            }
            if e.check.first().is_none_or(|c| c.trim().is_empty()) {
                bail!("extra[{i}] ({}): check needs a command", e.name);
            }
            if let Some(h) = &e.help
                && !h.starts_with("https://")
            {
                bail!("extra[{i}] ({}): help must be an https URL", e.name);
            }
        }
        Ok(())
    }
}
