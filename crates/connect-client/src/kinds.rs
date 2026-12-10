//! The devices' kinds for the reactions (127, 175): a device (any listed
//! one, or the one named) comes or goes, a charge crosses a level.

use serde::Deserialize;
use serde_json::{Value, json};
use spectra_core::bus::Event;
use spectra_core::model::{ConnectDevice, ConnectInfo};
use spectra_core::reactions::Registry;

/// `connect.connected`: `true|false` (any device) or `{ device, is }`.
#[derive(Deserialize, schemars::JsonSchema, Debug)]
#[serde(untagged)]
pub enum Connected {
    Any(bool),
    One {
        /// The device's name or id.
        device: String,
        /// In reach (true) or not (false).
        is: bool,
    },
}

impl Connected {
    fn parts(&self) -> (Option<&str>, bool) {
        match self {
            Connected::Any(b) => (None, *b),
            Connected::One { device, is } => (Some(device.as_str()), *is),
        }
    }
}

/// A charge: `below` and/or `above` a percent (strict); `device` its name
/// or id (none: any listed device in reach).
#[derive(Deserialize, schemars::JsonSchema, Debug, Default)]
#[serde(deny_unknown_fields)]
pub struct Level {
    /// Under this percent.
    pub below: Option<u8>,
    /// Over this percent.
    pub above: Option<u8>,
    /// Only this device (its name or id).
    pub device: Option<String>,
}

impl Level {
    fn holds(&self, p: u8) -> bool {
        self.below.is_none_or(|b| p < b) && self.above.is_none_or(|a| p > a)
    }

    fn fits(&self, d: &ConnectDevice) -> bool {
        self.device.as_deref().is_none_or(|q| d.is(q))
    }
}

fn parse<T: for<'de> Deserialize<'de>>(v: &Value) -> Option<T> {
    serde_json::from_value(v.clone()).ok()
}

fn change(e: &Event) -> Option<(&ConnectInfo, &ConnectInfo)> {
    match e {
        Event::ConnectChanged {
            before: Some(b),
            now,
        } => Some((b, now)),
        _ => None,
    }
}

fn data(d: Option<&ConnectDevice>) -> Value {
    json!({
        "device": d.map(|d| d.name.as_str()).unwrap_or_default(),
        "charge": d.and_then(|d| d.charge()),
    })
}

fn connected_changed(params: &Value, e: &Event) -> Option<Value> {
    let (b, now) = change(e)?;
    let p: Connected = parse(params)?;
    let (device, want) = p.parts();
    if b.connected(device) == now.connected(device) || now.connected(device) != want {
        return None;
    }
    // The device that came or went.
    let d = match device {
        Some(q) => now.device(q),
        None => now
            .listed()
            .find(|d| d.reachable == want && b.device(&d.id).is_some_and(|o| o.reachable != want))
            .or_else(|| now.main()),
    };
    Some(data(d))
}

/// A device's charge entered the range (it did not hold before; both known).
fn level_entered(params: &Value, e: &Event) -> Option<Value> {
    let (b, now) = change(e)?;
    let l: Level = parse(params)?;
    let d = now.charges().find_map(|(d, is)| {
        let was = b.device(&d.id)?.charge()?;
        (l.fits(d) && !l.holds(was) && l.holds(is)).then_some(d)
    })?;
    Some(data(Some(d)))
}

pub fn registry() -> Registry {
    Registry::new()
        .trigger::<Connected>(
            "connect.connected",
            "A device comes in reach (true) or the last goes (false); `{ device, is }` for one",
            connected_changed,
        )
        .trigger::<Level>(
            "connect.battery",
            "A device's charge goes under `below` or over `above` (`device`: only that one)",
            level_entered,
        )
        .condition::<Connected>(
            "connect.connected",
            "Some device (or `device`) is paired and in reach (true) or not (false)",
            |params, e| {
                let i = e.part::<ConnectInfo>()?;
                let p: Connected = parse(params)?;
                let (device, want) = p.parts();
                Some(i.connected(device) == want)
            },
        )
        .condition::<Level>(
            "connect.battery",
            "A device in reach (or `device`) has a charge under `below` / over `above`",
            |params, e| {
                let i = e.part::<ConnectInfo>()?;
                let l: Level = parse(params)?;
                Some(i.charges().any(|(d, c)| l.fits(d) && l.holds(c)))
            },
        )
}
