//! The battery's glyph and level: the one rule the bar item, the popout and
//! the lock show (power@1 carries both).

use spectra_contracts::power::{Charge, Level, State};

/// Low and critical only while on the battery.
pub fn level(s: &State) -> Level {
    if !s.on_battery {
        Level::Normal
    } else if s.percent <= s.critical {
        Level::Critical
    } else if s.percent <= s.low {
        Level::Low
    } else {
        Level::Normal
    }
}

/// The Material Symbols glyph: the fill level in seven steps, the charging
/// ones while charging, `power` on AC when not charging.
pub fn glyph(s: &State) -> &'static str {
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
