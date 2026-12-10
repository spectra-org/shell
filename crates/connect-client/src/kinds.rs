//! The phone's kinds for the reactions (127, 170): the main phone (`[connect]
//! device`, else the first paired one in reach) comes or goes, its charge
//! crosses a level.

use serde::Deserialize;
use serde_json::{Value, json};
use spectra_core::bus::Event;
use spectra_core::model::ConnectInfo;
use spectra_core::reactions::Registry;

/// A charge: `below` and/or `above` a percent (strict).
#[derive(Deserialize, schemars::JsonSchema, Debug, Default)]
#[serde(deny_unknown_fields)]
pub struct Level {
    /// Under this percent.
    pub below: Option<u8>,
    /// Over this percent.
    pub above: Option<u8>,
}

impl Level {
    fn holds(&self, p: u8) -> bool {
        self.below.is_none_or(|b| p < b) && self.above.is_none_or(|a| p > a)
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

fn data(p: &ConnectInfo) -> Value {
    let d = p.main();
    json!({
        "device": d.map(|d| d.name.as_str()).unwrap_or_default(),
        "charge": p.charge(),
    })
}

fn connected_changed(params: &Value, e: &Event) -> Option<Value> {
    let (b, now) = change(e)?;
    let want: bool = parse(params)?;
    (b.connected() != now.connected() && now.connected() == want).then(|| data(now))
}

/// The charge entered the range (it did not hold before; both known).
fn level_entered(params: &Value, e: &Event) -> Option<Value> {
    let (b, now) = change(e)?;
    let l: Level = parse(params)?;
    let (Some(was), Some(is)) = (b.charge(), now.charge()) else {
        return None;
    };
    (!l.holds(was) && l.holds(is)).then(|| data(now))
}

pub fn registry() -> Registry {
    Registry::new()
        .trigger::<bool>(
            "connect.connected",
            "The phone comes in reach (true) or goes (false)",
            connected_changed,
        )
        .trigger::<Level>(
            "connect.battery",
            "The phone's charge goes under `below` or over `above`",
            level_entered,
        )
        .condition::<bool>(
            "connect.connected",
            "The phone is paired and in reach (true) or not (false)",
            |params, e| {
                let p = e.part::<ConnectInfo>()?;
                Some(p.connected() == parse::<bool>(params)?)
            },
        )
        .condition::<Level>(
            "connect.battery",
            "The phone is in reach and its charge is under `below` / over `above`",
            |params, e| {
                let p = e.part::<ConnectInfo>()?;
                let l: Level = parse(params)?;
                Some(p.charge().is_some_and(|c| l.holds(c)))
            },
        )
}
