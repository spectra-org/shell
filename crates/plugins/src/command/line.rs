//! One line of a command module: JSON (Spectra's keys and Waybar's), a
//! version line, or plain text.

use serde::Deserialize;
use spectra_core::model::ModuleState;

/// The command line format this Spectra reads.
pub const FORMAT: u32 = 1;

/// A line's value.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Line {
    pub text: String,
    pub alt: String,
    pub icon: String,
    pub tooltip: String,
    pub state: ModuleState,
    pub class: Vec<String>,
    pub percentage: Option<u8>,
    /// Anything, for the plugin's look (`plugin.data`).
    pub data: serde_json::Value,
}

#[derive(Debug, PartialEq)]
pub enum Parsed {
    Value(Line),
    /// `{"version":N}`: the format the command speaks.
    Version(u32),
    /// Skipped; the reason for the log and Settings.
    Bad(String),
    /// Blank: nothing.
    Empty,
}

#[derive(Deserialize)]
#[serde(untagged)]
enum Class {
    One(String),
    Many(Vec<String>),
}

#[derive(Deserialize)]
struct Raw {
    version: Option<u32>,
    #[serde(default)]
    text: String,
    #[serde(default)]
    alt: String,
    #[serde(default)]
    icon: String,
    #[serde(default)]
    tooltip: String,
    state: Option<String>,
    class: Option<Class>,
    percentage: Option<f64>,
    #[serde(default)]
    data: serde_json::Value,
}

pub fn parse(line: &str) -> Parsed {
    let t = line.trim();
    if t.is_empty() {
        return Parsed::Empty;
    }
    if !t.starts_with('{') {
        return Parsed::Value(Line {
            text: t.to_string(),
            ..Default::default()
        });
    }
    let raw: Raw = match serde_json::from_str(t) {
        Ok(r) => r,
        Err(e) => return Parsed::Bad(format!("not JSON: {e}")),
    };
    let class = match raw.class {
        Some(Class::One(c)) => c.split_whitespace().map(String::from).collect(),
        Some(Class::Many(v)) => v,
        None => Vec::new(),
    };
    if let Some(v) = raw.version
        && raw.text.is_empty()
        && raw.alt.is_empty()
        && raw.data.is_null()
    {
        return Parsed::Version(v);
    }
    let state = match raw.state.as_deref() {
        Some(s) => match state_of(s) {
            Some(s) => s,
            None => return Parsed::Bad(format!("unknown state {s:?}")),
        },
        // Waybar scripts say it with a class.
        None => class.iter().find_map(|c| state_of(c)).unwrap_or_default(),
    };
    Parsed::Value(Line {
        text: raw.text,
        alt: raw.alt,
        icon: raw.icon,
        tooltip: raw.tooltip,
        state,
        class,
        percentage: raw.percentage.map(|p| p.clamp(0.0, 100.0).round() as u8),
        data: raw.data,
    })
}

fn state_of(s: &str) -> Option<ModuleState> {
    Some(match s {
        "on" | "connected" | "active" => ModuleState::On,
        "off" | "disconnected" | "inactive" => ModuleState::Off,
        "busy" | "connecting" => ModuleState::Busy,
        "warn" | "warning" => ModuleState::Warn,
        "error" | "critical" => ModuleState::Error,
        _ => return None,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn value(l: &str) -> Line {
        match parse(l) {
            Parsed::Value(v) => v,
            other => panic!("{other:?}"),
        }
    }

    #[test]
    fn spectra_keys() {
        let v = value(r#"{"text":"home","icon":"vpn_lock","tooltip":"WireGuard","state":"busy"}"#);
        assert_eq!(
            (v.text.as_str(), v.icon.as_str(), v.tooltip.as_str()),
            ("home", "vpn_lock", "WireGuard")
        );
        assert_eq!(v.state, ModuleState::Busy);
        let v = value(r#"{"text":"81%","data":{"mounts":[{"path":"/","used":81}]}}"#);
        assert_eq!(v.data["mounts"][0]["used"], 81);
    }

    #[test]
    fn waybar_keys() {
        let v =
            value(r#"{"text":"mullvad-nl","alt":"nl","class":"connected vpn","percentage":42.6}"#);
        assert_eq!(v.alt, "nl");
        assert_eq!(v.class, ["connected", "vpn"]);
        assert_eq!(v.state, ModuleState::On);
        assert_eq!(v.percentage, Some(43));
        let v = value(r#"{"text":"x","class":["disconnected"]}"#);
        assert_eq!(v.state, ModuleState::Off);
    }

    #[test]
    fn plain_text_bad_json_and_version() {
        assert_eq!(value("  12 unread ").text, "12 unread");
        assert!(matches!(parse(r#"{"text": "#), Parsed::Bad(e) if e.starts_with("not JSON")));
        assert!(
            matches!(parse(r#"{"text":"a","state":"sleepy"}"#), Parsed::Bad(e) if e.contains("sleepy"))
        );
        assert_eq!(parse(r#"{"version":1}"#), Parsed::Version(1));
        assert_eq!(parse(r#"{"version":2}"#), Parsed::Version(2));
        assert_eq!(parse("   "), Parsed::Empty);
    }
}
