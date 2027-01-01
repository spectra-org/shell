//! The bar's battery item (indicator@1) from power@1's state: the battery
//! glyph alone, no item without a laptop battery.

use spectra_contracts::indicator::{Actions, Charge as Mark, Item, Tone};
use spectra_contracts::power::{Charge, Level, State};

use super::battery::{glyph, level};

/// The item's mark: charging first, then low or critical.
fn mark(s: &State) -> Mark {
    if s.charge == Charge::Charging {
        return Mark::Charging;
    }
    match level(s) {
        Level::Critical => Mark::Critical,
        Level::Low => Mark::Low,
        Level::Normal => Mark::None,
    }
}

/// "3 h 12 min", "1 h 05 min", "38 min"; empty for 0 (unknown).
fn time(s: u64) -> String {
    if s == 0 {
        return String::new();
    }
    let m = ((s + 30) / 60).max(1);
    match m / 60 {
        0 => format!("{m} min"),
        h => format!("{h} h {:02} min", m % 60),
    }
}

/// What the item says in words.
fn words(s: &State) -> String {
    let p = s.percent;
    if s.charge == Charge::Charging {
        return format!("Battery {p}%, charging");
    }
    if !s.on_battery {
        return format!("Battery {p}%, plugged in");
    }
    match time(s.time_left_s) {
        t if t.is_empty() => format!("Battery {p}%"),
        t => format!("Battery {p}%, {t} left"),
    }
}

/// The node's items: the battery, or none without one.
pub fn items(s: &State) -> Vec<Item> {
    if !s.present {
        return Vec::new();
    }
    let mark = mark(s);
    vec![Item {
        id: "battery".into(),
        icon: glyph(s).into(),
        label: format!("{}%", s.percent),
        tooltip: words(s),
        tone: match mark {
            Mark::Charging => Tone::Active,
            Mark::Low => Tone::Warn,
            Mark::Critical => Tone::Urgent,
            Mark::None => Tone::Normal,
        },
        charge: mark,
        popout: "power-popout".into(),
        actions: Actions {
            primary: "popout".into(),
            secondary: String::new(),
            scroll: String::new(),
        },
        ..Item::default()
    }]
}
