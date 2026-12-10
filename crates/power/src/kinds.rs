//! The power kinds for the reactions (127, 166): triggers on a change,
//! conditions on the state, the profile action.

use serde::Deserialize;
use serde_json::{Value, json};
use spectra_core::bus::Event;
use spectra_core::model::PowerInfo;
use spectra_core::reactions::{Names, Registry};

/// A battery level: `below` and/or `above` a percent (strict).
#[derive(Deserialize, schemars::JsonSchema, Debug, Default)]
#[serde(deny_unknown_fields)]
pub struct Level {
    /// Under this percent.
    pub below: Option<u8>,
    /// Over this percent.
    pub above: Option<u8>,
}

/// Where the power comes from.
#[derive(Deserialize, schemars::JsonSchema, Debug, Clone, Copy, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum Source {
    Battery,
    Ac,
}

/// A power-profiles-daemon profile: "performance", "balanced", "power-saver".
#[derive(Deserialize, schemars::JsonSchema)]
#[serde(transparent)]
#[allow(dead_code)] // only checked and described; the loop reads the raw value
pub struct Profile(pub String);

fn parse<T: for<'de> Deserialize<'de>>(v: &Value) -> Option<T> {
    serde_json::from_value(v.clone()).ok()
}

impl Level {
    fn holds(&self, p: u8) -> bool {
        self.below.is_none_or(|b| p < b) && self.above.is_none_or(|a| p > a)
    }
}

fn on(source: Source, p: &PowerInfo) -> bool {
    p.on_battery == (source == Source::Battery)
}

/// The battery's level entered the range (it did not hold before).
fn level_entered(params: &Value, e: &Event) -> Option<Value> {
    let Event::PowerChanged {
        before: Some(b),
        now,
    } = e
    else {
        return None;
    };
    let l: Level = parse(params)?;
    (b.present && now.present && !l.holds(b.percent) && l.holds(now.percent))
        .then(|| json!({ "percent": now.percent }))
}

fn source_changed(params: &Value, e: &Event) -> Option<Value> {
    let Event::PowerChanged {
        before: Some(b),
        now,
    } = e
    else {
        return None;
    };
    let s: Source = parse(params)?;
    (now.upower && b.on_battery != now.on_battery && on(s, now))
        .then(|| json!({ "percent": now.percent }))
}

/// Battery mode switched to the asked value.
fn battery_mode_changed(params: &Value, e: &Event) -> Option<Value> {
    let Event::PowerChanged {
        before: Some(b),
        now,
    } = e
    else {
        return None;
    };
    let want: bool = parse(params)?;
    (b.battery_mode != now.battery_mode && now.battery_mode == want)
        .then(|| json!({ "percent": now.percent }))
}

fn profile_changed(params: &Value, e: &Event) -> Option<Value> {
    let Event::PowerChanged {
        before: Some(b),
        now,
    } = e
    else {
        return None;
    };
    let n = Names::from_params(params)?;
    (!b.profile.is_empty() && b.profile != now.profile && n.matches(&now.profile))
        .then(|| json!({ "profile": now.profile }))
}

pub fn registry() -> Registry {
    Registry::new()
        .trigger::<Level>(
            "power.battery",
            "The battery's percent goes under `below` or over `above`",
            level_entered,
        )
        .trigger::<Source>(
            "power.source",
            "The power source switches to \"battery\" or \"ac\"",
            source_changed,
        )
        .trigger::<bool>(
            "power.battery_mode",
            "Battery mode turns on (true) or off (false)",
            battery_mode_changed,
        )
        .trigger::<Names>(
            "power.profile",
            "The power profile switches to one of these",
            profile_changed,
        )
        .condition::<Level>(
            "power.battery",
            "A battery is there and its percent is under `below` / over `above`",
            |params, e| {
                let p = e.part::<PowerInfo>()?;
                let l: Level = parse(params)?;
                Some(p.present && l.holds(p.percent))
            },
        )
        .condition::<Source>(
            "power.source",
            "Running on \"battery\" or on \"ac\" (a desktop counts as ac)",
            |params, e| {
                let p = e.part::<PowerInfo>()?;
                Some(on(parse(params)?, p))
            },
        )
        .condition::<bool>(
            "power.battery_mode",
            "Battery mode holds (true) or not (false): on the battery with `[power.battery_mode]` on",
            |params, e| {
                let p = e.part::<PowerInfo>()?;
                Some(p.battery_mode == parse::<bool>(params)?)
            },
        )
        .condition::<Names>(
            "power.profile",
            "The power profile is one of these",
            |params, e| {
                let p = e.part::<PowerInfo>()?;
                Some(Names::from_params(params)?.matches(&p.profile))
            },
        )
        .action::<Profile>("power.profile", "Switch the power profile")
}
