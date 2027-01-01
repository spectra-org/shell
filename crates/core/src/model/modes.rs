use std::sync::Arc;

use serde::{Deserialize, Serialize};

/// A mode Spectra switches on and off: a shipped preset (a game on screen,
/// a screen share, the session locked) or one defined under
/// `[modes.<name>]`. The presets keep variants so the state lists them in
/// the same order as before user modes existed.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Mode {
    Gaming,
    Sharing,
    Locked,
    /// A user-defined mode; its name matches `[a-z][a-z0-9_-]*`.
    User(Arc<str>),
}

impl Mode {
    /// The lowercase name used in the protocol and in `modes` config maps.
    pub fn name(&self) -> &str {
        match self {
            Mode::Gaming => "gaming",
            Mode::Sharing => "sharing",
            Mode::Locked => "locked",
            Mode::User(n) => n,
        }
    }

    /// The mode called `name`, if that is a valid mode name.
    pub fn parse(name: &str) -> Result<Mode, String> {
        Ok(match name {
            "gaming" => Mode::Gaming,
            "sharing" => Mode::Sharing,
            "locked" => Mode::Locked,
            n if valid_name(n) => Mode::User(n.into()),
            n => {
                return Err(format!(
                    "invalid mode name {n:?} (lowercase letters, digits, - and _, starting with a letter)"
                ));
            }
        })
    }
}

fn valid_name(n: &str) -> bool {
    let mut c = n.chars();
    c.next().is_some_and(|f| f.is_ascii_lowercase())
        && c.all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '-' || c == '_')
}

impl std::fmt::Display for Mode {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(self.name())
    }
}

impl Serialize for Mode {
    fn serialize<S: serde::Serializer>(&self, s: S) -> Result<S::Ok, S::Error> {
        s.serialize_str(self.name())
    }
}

impl<'de> Deserialize<'de> for Mode {
    fn deserialize<D: serde::Deserializer<'de>>(d: D) -> Result<Self, D::Error> {
        let s = std::borrow::Cow::<str>::deserialize(d)?;
        Mode::parse(&s).map_err(serde::de::Error::custom)
    }
}

impl schemars::JsonSchema for Mode {
    fn schema_name() -> std::borrow::Cow<'static, str> {
        "Mode".into()
    }

    fn json_schema(_: &mut schemars::SchemaGenerator) -> schemars::Schema {
        schemars::json_schema!({
            "description": "A mode: `gaming`, `sharing`, `locked` or one defined under `[modes.<name>]`.",
            "type": "string",
            "pattern": "^[a-z][a-z0-9_-]*$"
        })
    }
}

/// How a module shows itself while a mode is on.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum ModeView {
    Normal,
    Hidden,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Manual {
    Auto,
    On,
    Off,
}

/// A mode as the engine holds it now (`modes@1`, 198); hidden helper modes
/// are not listed.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ModeStatus {
    pub mode: Mode,
    pub on: bool,
    /// `auto`, or forced on or off.
    pub setting: Manual,
    /// `spectra mode <name> on|off|auto` may switch it.
    pub switchable: bool,
    /// Why it is on or off, in words; empty for a mode at rest.
    pub reason: String,
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn user_modes_parse_and_presets_keep_their_order() {
        let m: Vec<Mode> = serde_json::from_str(r#"["meeting","locked","gaming"]"#).unwrap();
        let mut s = m.clone();
        s.sort();
        assert_eq!(
            s,
            vec![Mode::Gaming, Mode::Locked, Mode::User("meeting".into())]
        );
        assert_eq!(
            serde_json::to_string(&s).unwrap(),
            r#"["gaming","locked","meeting"]"#
        );
        assert!(serde_json::from_str::<Mode>(r#""Bad Name""#).is_err());
        assert!(serde_json::from_str::<Mode>(r#""""#).is_err());
        assert!(Mode::parse("focus_2-x").is_ok());
    }
}
