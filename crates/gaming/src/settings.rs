//! `[gaming.overlay]`, `[gaming.clips]`, `[gaming.mixer]`: plain
//! settings; the overlay's look lives in the shell, clips in capture.

use std::path::PathBuf;

use serde::{Deserialize, Deserializer};

/// Where the overlay lives: `panel` (side panel, default) or `strip` (a HUD
/// strip on the game's monitor); `card` (over the game) is not built yet.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Place {
    #[default]
    Panel,
    Strip,
    Card,
}

impl Place {
    pub fn as_str(self) -> &'static str {
        match self {
            Place::Panel => "panel",
            Place::Strip => "strip",
            Place::Card => "card",
        }
    }
}

/// An edge of the game's monitor.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Edge {
    #[default]
    Top,
    Bottom,
}

impl Edge {
    pub fn as_str(self) -> &'static str {
        match self {
            Edge::Top => "top",
            Edge::Bottom => "bottom",
        }
    }
}

/// `[gaming.overlay]`: the game overlay.
#[derive(Deserialize, Debug, Clone, Default, PartialEq, Eq, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Overlay {
    pub place: Place,
    /// The strip's edge of the game's monitor.
    pub strip_edge: Edge,
}

/// The replay buffer (gpu-screen-recorder) while a game session lives.
#[derive(Deserialize, Debug, Clone, PartialEq, Eq, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Clips {
    /// Keep a replay buffer of the game's monitor while a game session lives.
    pub enable: bool,
    /// Seconds kept, 5-300.
    #[schemars(range(min = 5, max = 300))]
    pub length_s: u32,
    /// Where saved clips go: an absolute path or one starting with `~/`.
    #[serde(deserialize_with = "dir_from")]
    pub dir: PathBuf,
}

impl Default for Clips {
    fn default() -> Self {
        Clips {
            enable: false,
            length_s: 30,
            dir: home_join("Videos/Clips"),
        }
    }
}

/// The overlay's sound card: the game's own streams, these voice apps
/// (names as the media widget matches them) and the default mic.
#[derive(Deserialize, Debug, Clone, PartialEq, Eq, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Mixer {
    /// Voice chat apps whose streams the Sound card controls, up to 32 names.
    pub voice: Vec<String>,
}

impl Default for Mixer {
    fn default() -> Self {
        Mixer {
            voice: ["vesktop", "discord", "webcord", "teamspeak", "mumble"]
                .map(String::from)
                .to_vec(),
        }
    }
}

fn home_join(rest: &str) -> PathBuf {
    std::env::var_os("HOME")
        .filter(|h| !h.is_empty())
        .map(|h| PathBuf::from(h).join(rest))
        .unwrap_or_else(|| PathBuf::from(rest))
}

fn dir_from<'de, D: Deserializer<'de>>(d: D) -> Result<PathBuf, D::Error> {
    let s = String::deserialize(d)?;
    Ok(match s.strip_prefix("~/") {
        Some(rest) => home_join(rest),
        None => PathBuf::from(s),
    })
}

pub fn validate(overlay: &Overlay, clips: &Clips, mixer: &Mixer) -> anyhow::Result<()> {
    if overlay.place == Place::Card {
        anyhow::bail!(
            "gaming.overlay: place = \"card\" is not built yet (092); use \"panel\" or \"strip\""
        );
    }
    if !(5..=300).contains(&clips.length_s) {
        anyhow::bail!("gaming.clips: length_s = {} must be 5-300", clips.length_s);
    }
    if clips.dir.as_os_str().is_empty() || clips.dir.is_relative() {
        anyhow::bail!("gaming.clips: dir must be an absolute path (or start with ~/)");
    }
    if mixer
        .voice
        .iter()
        .any(|v| v.trim().is_empty() || v.len() > 64)
        || mixer.voice.len() > 32
    {
        anyhow::bail!("gaming.mixer: voice takes up to 32 app names, each 1-64 bytes");
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn defaults_and_checks() {
        let (o, c, m) = (Overlay::default(), Clips::default(), Mixer::default());
        assert!(validate(&o, &c, &m).is_ok());
        assert_eq!((o.place, o.strip_edge), (Place::Panel, Edge::Top));
        assert_eq!((c.enable, c.length_s), (false, 30));
        assert!(c.dir.ends_with("Videos/Clips"));
        assert!(m.voice.contains(&"vesktop".to_string()));
        let card = Overlay {
            place: Place::Card,
            ..o.clone()
        };
        assert!(
            validate(&card, &c, &m)
                .unwrap_err()
                .to_string()
                .contains("not built")
        );
        let short = Clips {
            length_s: 2,
            ..c.clone()
        };
        assert!(validate(&o, &short, &m).is_err());
        let rel = Clips {
            dir: "clips".into(),
            ..c
        };
        assert!(validate(&o, &rel, &m).is_err());
    }
}
