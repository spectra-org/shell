use serde::{Deserialize, Serialize};

/// Whether the polkit dialog's Details start open.
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum PolkitDetails {
    #[default]
    Collapsed,
    Open,
}

/// The shell's polkit agent, `[polkit]` (172).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct PolkitInfo {
    /// The shell registers as the session's polkit agent.
    pub enable: bool,
    pub details: PolkitDetails,
}

crate::part!(PolkitInfo = "polkit");

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn off_by_default_and_lowercase() {
        let v = serde_json::to_value(PolkitInfo::default()).unwrap();
        assert_eq!(
            v,
            serde_json::json!({"enable": false, "details": "collapsed"})
        );
    }
}
