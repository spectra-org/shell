use std::collections::BTreeMap;

/// Brightness per controllable monitor, 0-100.
pub type BrightnessMap = BTreeMap<String, u8>;

/// A requested brightness change: an absolute percent or +/-N steps.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum BrightnessChange {
    Value(u8),
    Step(i32),
}

impl BrightnessChange {
    /// Exactly one of `value` / `step`; `value` at most 100.
    pub fn from_parts(value: Option<u8>, step: Option<i32>) -> Result<Self, String> {
        match (value, step) {
            (Some(v), None) if v <= 100 => Ok(BrightnessChange::Value(v)),
            (Some(v), None) => Err(format!("brightness: value {v} is above 100")),
            (None, Some(s)) => Ok(BrightnessChange::Step(s)),
            _ => Err("brightness: give exactly one of value or step".into()),
        }
    }
}

crate::part!(BrightnessMap = "brightness");
