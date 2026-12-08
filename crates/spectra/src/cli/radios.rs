//! `spectra airplane [on|off|toggle]` (166 AP1).

use std::path::Path;

use clap::ValueEnum;

use super::send;

#[derive(Clone, Copy, ValueEnum)]
pub enum Switch {
    On,
    Off,
    Toggle,
}

pub async fn airplane(path: &Path, s: Switch) -> anyhow::Result<()> {
    send(path, msg(s)).await
}

fn msg(s: Switch) -> serde_json::Value {
    match s {
        Switch::On => serde_json::json!({"type":"airplane","on":true}),
        Switch::Off => serde_json::json!({"type":"airplane","on":false}),
        Switch::Toggle => serde_json::json!({"type":"airplane"}),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn msg_shape() {
        assert_eq!(msg(Switch::Toggle), serde_json::json!({"type":"airplane"}));
        assert_eq!(
            msg(Switch::Off),
            serde_json::json!({"type":"airplane","on":false})
        );
    }
}
