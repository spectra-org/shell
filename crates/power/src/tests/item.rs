//! The bar's battery item from power@1's state.

use spectra_contracts::indicator::{Charge as Mark, Tone};
use spectra_contracts::power::{Charge, State};

use crate::node::items;

fn st(percent: u8, charge: Charge, on_battery: bool, time_left_s: u64) -> State {
    State {
        upower: true,
        present: true,
        percent,
        charge,
        on_battery,
        time_left_s,
        low: 15,
        critical: 5,
        ..State::default()
    }
}

fn one(s: State) -> (String, String, Tone, Mark) {
    let i = items(&s).pop().expect("an item");
    (i.icon, i.tooltip, i.tone, i.charge)
}

#[test]
fn no_battery_no_item() {
    assert!(items(&State::default()).is_empty());
}

#[test]
fn discharging_charging_and_on_ac() {
    use Charge::*;
    let (icon, words, tone, mark) = one(st(80, Discharging, true, 11520));
    assert_eq!(
        (icon.as_str(), words.as_str()),
        ("battery_5_bar", "Battery 80%, 3 h 12 min left")
    );
    assert_eq!((tone, mark), (Tone::Normal, Mark::None));
    let (icon, words, tone, mark) = one(st(64, Charging, false, 3900));
    assert_eq!(
        (icon.as_str(), words.as_str()),
        ("battery_charging_60", "Battery 64%, charging")
    );
    assert_eq!((tone, mark), (Tone::Active, Mark::Charging));
    let (icon, words, _, mark) = one(st(100, Full, false, 0));
    assert_eq!(
        (icon.as_str(), words.as_str(), mark),
        ("power", "Battery 100%, plugged in", Mark::None)
    );
}

#[test]
fn low_and_critical_only_on_the_battery() {
    use Charge::*;
    let (icon, words, tone, mark) = one(st(15, Discharging, true, 2280));
    assert_eq!(
        (icon.as_str(), words.as_str()),
        ("battery_1_bar", "Battery 15%, 38 min left")
    );
    assert_eq!((tone, mark), (Tone::Warn, Mark::Low));
    let (icon, _, tone, mark) = one(st(5, Discharging, true, 0));
    assert_eq!(
        (icon.as_str(), tone, mark),
        ("battery_alert", Tone::Urgent, Mark::Critical)
    );
    assert_eq!(one(st(5, Pending, false, 0)).3, Mark::None);
    assert_eq!(one(st(97, Discharging, true, 0)).0, "battery_full");
}
