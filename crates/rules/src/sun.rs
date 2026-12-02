//! Sunrise and sunset from a latitude and longitude, computed here (NOAA's
//! general solar position formulas, about a minute off): no network, so
//! no location ever leaves the machine (136).

use std::f64::consts::PI;

use chrono::{Datelike, NaiveDate};

use crate::model::Sun;

/// `"lat,lon"` in degrees.
pub fn parse_location(s: &str) -> Result<(f64, f64), String> {
    let bad = || format!("reactions.location: \"lat,lon\" in degrees, got {s:?}");
    let (lat, lon) = s.split_once(',').ok_or_else(bad)?;
    let (lat, lon): (f64, f64) = (
        lat.trim().parse().map_err(|_| bad())?,
        lon.trim().parse().map_err(|_| bad())?,
    );
    if !(-90.0..=90.0).contains(&lat) || !(-180.0..=180.0).contains(&lon) {
        return Err(bad());
    }
    Ok((lat, lon))
}

/// Sunrise and sunset on `date` at `lat`/`lon`, in local minutes for a
/// zone `offset_min` east of UTC.
pub fn times(date: NaiveDate, lat: f64, lon: f64, offset_min: i32) -> Sun {
    let g = 2.0 * PI / 365.0 * (f64::from(date.ordinal()) - 1.0);
    let eqtime = 229.18
        * (0.000075 + 0.001868 * g.cos()
            - 0.032077 * g.sin()
            - 0.014615 * (2.0 * g).cos()
            - 0.040849 * (2.0 * g).sin());
    let decl = 0.006918 - 0.399912 * g.cos() + 0.070257 * g.sin() - 0.006758 * (2.0 * g).cos()
        + 0.000907 * (2.0 * g).sin()
        - 0.002697 * (3.0 * g).cos()
        + 0.00148 * (3.0 * g).sin();
    let lat = lat.to_radians();
    // The sun's centre 0.833° below the horizon: refraction and its radius.
    let cos_ha = 90.833f64.to_radians().cos() / (lat.cos() * decl.cos()) - lat.tan() * decl.tan();
    if !(-1.0..=1.0).contains(&cos_ha) {
        return Sun {
            rise: None,
            set: None,
        };
    }
    let ha = cos_ha.acos().to_degrees();
    let local = |utc: f64| Some((utc.round() as i32 + offset_min).rem_euclid(1440) as u16);
    Sun {
        rise: local(720.0 - 4.0 * (lon + ha) - eqtime),
        set: local(720.0 - 4.0 * (lon - ha) - eqtime),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn near(got: Option<u16>, h: u16, m: u16) {
        let got = got.expect("a time") as i32;
        let want = (h * 60 + m) as i32;
        assert!((got - want).abs() <= 3, "{got} vs {want}");
    }

    #[test]
    fn vienna_summer_and_winter() {
        let (lat, lon) = (48.21, 16.37);
        let june = times(NaiveDate::from_ymd_opt(2026, 6, 21).unwrap(), lat, lon, 120);
        near(june.rise, 4, 53);
        near(june.set, 20, 58);
        let dec = times(NaiveDate::from_ymd_opt(2026, 12, 21).unwrap(), lat, lon, 60);
        near(dec.rise, 7, 43);
        near(dec.set, 16, 0);
    }

    #[test]
    fn polar_night_has_no_sunrise() {
        let s = times(
            NaiveDate::from_ymd_opt(2026, 12, 21).unwrap(),
            78.2,
            15.6,
            60,
        );
        assert_eq!(s.rise, None);
        assert_eq!(s.set, None);
    }

    #[test]
    fn locations_parse_and_check_ranges() {
        assert_eq!(parse_location("48.2, 16.4"), Ok((48.2, 16.4)));
        for s in ["48.2", "91,0", "0,181", "a,b", ""] {
            assert!(parse_location(s).is_err(), "{s}");
        }
    }
}
