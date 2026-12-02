//! A time window's ends: a clock time or the sun (136), and the window's
//! short form `"06:00-11:00"`, `"sunset-30m-06:00"`.

use super::Clock;

/// Sunrise and sunset on one day, local minutes after midnight; `None`
/// when the sun does not rise or set that day (polar day or night).
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Sun {
    pub rise: Option<u16>,
    pub set: Option<u16>,
}

/// One end of a window.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Endpoint {
    At(Clock),
    /// Sunrise (`set` false) or sunset, moved by `offset` minutes.
    Sun {
        set: bool,
        offset: i16,
    },
}

impl Endpoint {
    pub fn parse(s: &str) -> Result<Endpoint, String> {
        match Self::prefix(s.trim())? {
            (e, "") => Ok(e),
            _ => Err(format!(
                "a time is \"HH:MM\", \"sunrise\" or \"sunset\" (\"sunset-30m\"), got {s:?}"
            )),
        }
    }

    /// The endpoint at the start of `s` and what follows it.
    fn prefix(s: &str) -> Result<(Endpoint, &str), String> {
        for (word, set) in [("sunrise", false), ("sunset", true)] {
            if let Some(rest) = s.strip_prefix(word) {
                let (offset, rest) = offset(rest);
                return Ok((Endpoint::Sun { set, offset }, rest));
            }
        }
        let n = (0..=s.len().min(5))
            .rev()
            .find(|&i| s.is_char_boundary(i))
            .unwrap_or(0);
        let (head, rest) = s.split_at(n);
        Ok((Endpoint::At(Clock::parse(head)?), rest))
    }

    pub fn needs_sun(&self) -> bool {
        matches!(self, Endpoint::Sun { .. })
    }

    /// Minutes after midnight on a day with `sun`; `None` when the sun does
    /// not rise or set then (or no location is known).
    pub fn resolve(&self, sun: Option<Sun>) -> Option<u16> {
        match *self {
            Endpoint::At(c) => Some(c.0),
            Endpoint::Sun { set, offset } => {
                let sun = sun?;
                let base = if set { sun.set } else { sun.rise }?;
                Some((i32::from(base) + i32::from(offset)).rem_euclid(1440) as u16)
            }
        }
    }
}

/// A `+30m`, `-1h` after a sun word; none: 0 and `s` as it was.
fn offset(s: &str) -> (i16, &str) {
    let sign = match s.as_bytes().first() {
        Some(b'+') => 1,
        Some(b'-') => -1,
        _ => return (0, s),
    };
    let digits = s[1..].bytes().take_while(u8::is_ascii_digit).count();
    let unit = s.as_bytes().get(1 + digits);
    let mult = match unit {
        Some(b'm') => 1,
        Some(b'h') => 60,
        _ => return (0, s),
    };
    match s[1..1 + digits].parse::<i16>() {
        Ok(n) if digits > 0 && n.saturating_mul(mult) <= 720 => (sign * n * mult, &s[2 + digits..]),
        _ => (0, s),
    }
}

impl std::fmt::Display for Endpoint {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match *self {
            Endpoint::At(c) => write!(f, "{c}"),
            Endpoint::Sun { set, offset } => {
                f.write_str(if set { "sunset" } else { "sunrise" })?;
                let sign = if offset < 0 { '-' } else { '+' };
                match offset.unsigned_abs() {
                    0 => Ok(()),
                    n if n % 60 == 0 => write!(f, "{sign}{}h", n / 60),
                    n => write!(f, "{sign}{n}m"),
                }
            }
        }
    }
}

/// `"06:00-11:00"`, `"11:00-sunset"`, `"sunset-30m-sunrise+1h"`.
pub fn parse_window(s: &str) -> Result<(Endpoint, Endpoint), String> {
    let bad = || {
        format!(
            "time: a window is \"HH:MM-HH:MM\" (or sunrise/sunset, \"sunset-30m-06:00\"), got {s:?}"
        )
    };
    let (from, rest) = Endpoint::prefix(s.trim()).map_err(|_| bad())?;
    let rest = rest.trim_start().strip_prefix('-').ok_or_else(bad)?;
    let to = Endpoint::parse(rest).map_err(|_| bad())?;
    Ok((from, to))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sun(set: bool, offset: i16) -> Endpoint {
        Endpoint::Sun { set, offset }
    }

    #[test]
    fn windows_parse_with_sun_words_and_offsets() {
        let at = |h: u16, m: u16| Endpoint::At(Clock(h * 60 + m));
        for (s, want) in [
            ("06:00-11:00", (at(6, 0), at(11, 0))),
            ("11:00-sunset", (at(11, 0), sun(true, 0))),
            ("sunset-06:00", (sun(true, 0), at(6, 0))),
            ("sunset-30m-06:00", (sun(true, -30), at(6, 0))),
            ("sunrise+1h-sunset-90m", (sun(false, 60), sun(true, -90))),
            (" 22:00 - 02:00 ", (at(22, 0), at(2, 0))),
        ] {
            assert_eq!(parse_window(s), Ok(want), "{s}");
        }
        for s in [
            "06:00",
            "6-11",
            "25:00-01:00",
            "sunset-",
            "noon-11:00",
            "06:00-11:00x",
        ] {
            assert!(parse_window(s).is_err(), "{s}");
        }
    }

    #[test]
    fn endpoints_print_as_written() {
        for s in ["08:05", "sunset", "sunrise+1h", "sunset-30m", "sunset+90m"] {
            assert_eq!(Endpoint::parse(s).unwrap().to_string(), s);
        }
    }

    #[test]
    fn sun_endpoints_resolve_on_the_day_and_wrap() {
        let s = Some(Sun {
            rise: Some(7 * 60),
            set: Some(16 * 60),
        });
        assert_eq!(sun(true, -30).resolve(s), Some(15 * 60 + 30));
        assert_eq!(sun(false, -480).resolve(s), Some(23 * 60));
        assert_eq!(sun(true, 0).resolve(None), None, "no location");
        let polar = Some(Sun {
            rise: None,
            set: None,
        });
        assert_eq!(sun(false, 0).resolve(polar), None);
        assert_eq!(Endpoint::At(Clock(5)).resolve(None), Some(5));
    }
}
