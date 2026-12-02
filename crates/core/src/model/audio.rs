use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

/// The bar's audio entry.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct BarAudio {
    /// Volume change per wheel step, as a fraction (0.05 = 5 %).
    pub step: f64,
    /// Highest volume the entry and its popout set, as a fraction (1.0 = 100 %).
    pub max: f64,
    pub look: AudioLook,
    /// Node name -> symbol, overriding the guess.
    pub icons: BTreeMap<String, AudioIcon>,
    /// Output node names left out of the switching and the popout.
    pub skip: Vec<String>,
    /// Input node names left out of the popout.
    pub skip_inputs: Vec<String>,
    pub click: AudioClick,
    pub middle_click: AudioClick,
    pub right_click: AudioClick,
    pub scroll: AudioScroll,
    pub popout: AudioPopout,
}

impl Default for BarAudio {
    fn default() -> Self {
        Self {
            step: 0.05,
            max: 1.0,
            look: AudioLook::default(),
            icons: BTreeMap::new(),
            skip: Vec::new(),
            skip_inputs: Vec::new(),
            click: AudioClick::NextOutput,
            middle_click: AudioClick::Mute,
            right_click: AudioClick::Popout,
            scroll: AudioScroll::Volume,
            popout: AudioPopout::default(),
        }
    }
}

/// What a click on the bar's audio entry does.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "kebab-case")]
pub enum AudioClick {
    NextOutput,
    Mute,
    /// Opens the popout pinned.
    Popout,
    None,
}

/// What the wheel on the bar's audio entry does.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum AudioScroll {
    #[default]
    Volume,
    /// Next or previous output.
    Output,
    None,
}

/// The audio popout.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct AudioPopout {
    /// Off: the bar's audio entry has no popout.
    pub enable: bool,
    pub open: AudioPopoutOpen,
    /// Which parts, in this order.
    pub sections: Vec<AudioSection>,
}

impl Default for AudioPopout {
    fn default() -> Self {
        Self {
            enable: true,
            open: AudioPopoutOpen::default(),
            sections: vec![
                AudioSection::Outputs,
                AudioSection::Volume,
                AudioSection::Inputs,
                AudioSection::Mic,
            ],
        }
    }
}

/// How the audio popout opens: on hover, or only by a click action
/// set to `popout`.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum AudioPopoutOpen {
    #[default]
    Hover,
    Click,
}

/// A part of the audio popout.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum AudioSection {
    Outputs,
    Volume,
    Inputs,
    Mic,
}

/// How the bar's audio entry is drawn: the output's symbol in a volume
/// ring (default), alone, a pill with every output, over a volume line, or
/// a plain volume bar.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum AudioLook {
    Output,
    #[default]
    Ring,
    Outputs,
    Bar,
    Volume,
}

/// An output's symbol.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum AudioIcon {
    Headphones,
    Speaker,
    Tv,
}
