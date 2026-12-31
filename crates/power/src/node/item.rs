//! The bar's battery item (indicator@1) from power@1's state: the battery
//! glyph alone, no item without a laptop battery.

use spectra_contracts::indicator::{Actions, Charge as Mark, Item, Tone};
use spectra_contracts::power::{Charge, State};

/// "critical" or "low", only while on the battery.
fn level(s: &State) -> Mark {
    if s.charge == Charge::Charging {
        Mark::Charging
    } else if !s.on_battery {
        Mark::None
    } else if s.percent <= s.critical {
        Mark::Critical
    } else if s.percent <= s.low {
        Mark::Low
    } else {
        Mark::None
    }
}

/// The Material Symbols glyph: the fill level in seven steps, the charging
/// ones while charging, `power` on AC when not charging.
fn glyph(s: &State) -> &'static str {
    let p = s.percent;
    if s.charge == Charge::Charging {
        return match p {
            95.. => "battery_charging_full",
            80.. => "battery_charging_80",
            60.. => "battery_charging_60",
            50.. => "battery_charging_50",
            30.. => "battery_charging_30",
            _ => "battery_charging_20",
        };
    }
    if !s.on_battery {
        return "power";
    }
    if p <= s.critical {
        return "battery_alert";
    }
    if p >= 95 {
        return "battery_full";
    }
    [
        "battery_0_bar",
        "battery_1_bar",
        "battery_2_bar",
        "battery_3_bar",
        "battery_4_bar",
        "battery_5_bar",
        "battery_6_bar",
    ][usize::from(p) * 7 / 100]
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
    let mark = level(s);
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
