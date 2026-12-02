//! `spectra brightness up|down|set` (all controllable monitors unless --monitor).

use std::path::Path;

use clap::Subcommand;

use super::send;

#[derive(Subcommand)]
pub enum BrightnessCmd {
    /// One step up.
    Up {
        /// main, comms, media, a port name or desc:<text>.
        #[arg(long)]
        monitor: Option<String>,
    },
    /// One step down.
    Down {
        #[arg(long)]
        monitor: Option<String>,
    },
    /// Set a percentage.
    Set {
        #[arg(value_parser = clap::value_parser!(u8).range(0..=100))]
        value: u8,
        #[arg(long)]
        monitor: Option<String>,
    },
}

pub async fn run(path: &Path, cmd: BrightnessCmd) -> anyhow::Result<()> {
    let msg = match cmd {
        BrightnessCmd::Up { monitor } => msg(monitor, None, Some(1)),
        BrightnessCmd::Down { monitor } => msg(monitor, None, Some(-1)),
        BrightnessCmd::Set { value, monitor } => msg(monitor, Some(value), None),
    };
    send(path, msg).await
}

/// Exactly one of `value` (0-100) or `step` (+-1).
fn msg(monitor: Option<String>, value: Option<u8>, step: Option<i32>) -> serde_json::Value {
    let mut m = serde_json::json!({"type":"brightness"});
    if let Some(x) = monitor {
        m["monitor"] = x.into();
    }
    if let Some(v) = value {
        m["value"] = v.into();
    }
    if let Some(s) = step {
        m["step"] = s.into();
    }
    m
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn msg_shape() {
        assert_eq!(
            msg(None, None, Some(1)),
            serde_json::json!({"type":"brightness","step":1})
        );
        assert_eq!(
            msg(Some("DP-1".into()), Some(40), None),
            serde_json::json!({"type":"brightness","monitor":"DP-1","value":40})
        );
    }
}
