//! Screen shares: `screencastv2>>STATE,KIND,TARGET`.
//!
//! Hyprland 0.57.1 (src/managers/screenshare/ScreenshareSession.cpp) sends
//! the monitor name for `monitor` and `region` (the region's box is not
//! sent), the workspace name for `workspace`, and the window *title* for
//! `window`. The title never leaves this crate: it is matched against
//! `j/clients` here, and only the window's address (when exactly one window
//! has that title) goes on the bus.

use std::collections::HashMap;

use serde::Deserialize;
use spectra_core::bus::Event;
use spectra_core::model::{CastKind, WindowLook};

/// One parsed line. `Window` keeps the title for the resolver only.
#[derive(Debug, PartialEq)]
pub(crate) enum Line {
    Plain(Box<Event>),
    Window { on: bool, title: String },
}

/// Parses a `screencastv2` line; `None` for other or malformed lines.
/// Unknown kind strings are never forwarded (they become `Other`).
pub(crate) fn parse(line: &[u8]) -> Option<Line> {
    let rest = line.strip_prefix(b"screencastv2>>")?;
    let rest = rest.strip_suffix(b"\n").unwrap_or(rest);
    let mut parts = rest.splitn(3, |b| *b == b',');
    let on = match parts.next()? {
        b"1" => true,
        b"0" => false,
        _ => return None,
    };
    let kind = parts.next()?;
    let target = parts.next().unwrap_or_default();
    let name = || (!target.is_empty()).then(|| String::from_utf8_lossy(target).into_owned());
    let plain = |kind, monitor, workspace| {
        Some(Line::Plain(Box::new(Event::Screencast {
            on,
            kind,
            monitor,
            workspace,
            window: None,
        })))
    };
    match kind {
        b"monitor" => plain(CastKind::Monitor, name(), None),
        b"region" => plain(CastKind::Region, name(), None),
        b"workspace" => plain(CastKind::Workspace, None, name()),
        b"window" => Some(Line::Window {
            on,
            title: String::from_utf8_lossy(target).into_owned(),
        }),
        b"" => None,
        _ => plain(CastKind::Other, None, None),
    }
}

#[derive(Deserialize)]
struct Client {
    #[serde(default)]
    address: String,
    #[serde(default)]
    title: String,
}

/// The address of the one client with exactly this title.
fn unique(clients_json: &str, title: &str) -> Option<String> {
    let clients: Vec<Client> = serde_json::from_str(clients_json).ok()?;
    let mut hits = clients
        .into_iter()
        .filter(|c| c.title == title && !c.address.is_empty());
    let first = hits.next()?;
    hits.next().is_none().then_some(first.address)
}

/// Window shares by title, remembered from their start so a stop finds its
/// window even after the window is gone (Hyprland stops a window share on
/// unmap).
#[derive(Default)]
pub(crate) struct Windows {
    by_title: HashMap<String, String>,
}

impl Windows {
    /// The address for this start/stop. `clients` is `j/clients` (asked only
    /// when needed); `None` when no single window matches.
    pub(crate) fn resolve(
        &mut self,
        on: bool,
        title: &str,
        clients: impl FnOnce() -> Option<String>,
    ) -> Option<String> {
        if !on && let Some(a) = self.by_title.remove(title) {
            return Some(a);
        }
        let address = unique(&clients()?, title)?;
        if on {
            self.by_title.insert(title.to_string(), address.clone());
        } else {
            self.by_title.retain(|_, a| *a != address);
        }
        Some(address)
    }

    /// Whether `resolve` will ask for the clients.
    pub(crate) fn needs_clients(&self, on: bool, title: &str) -> bool {
        on || !self.by_title.contains_key(title)
    }

    pub(crate) fn event(on: bool, address: Option<String>) -> Event {
        Event::Screencast {
            on,
            kind: CastKind::Window,
            monitor: None,
            workspace: None,
            window: address,
        }
    }
}

/// `SPECTRA_SHARE_DEBUG=1`: the raw screencast lines as Spectra
/// sees them, window titles left out, with milliseconds since start.
pub(crate) fn debug(msg: &str) {
    use std::sync::OnceLock;
    use std::time::Instant;
    static ON: OnceLock<Option<Instant>> = OnceLock::new();
    let start = *ON.get_or_init(|| {
        (std::env::var("SPECTRA_SHARE_DEBUG").as_deref() == Ok("1")).then(Instant::now)
    });
    if let Some(t) = start {
        eprintln!(
            "share-debug: +{} ms hyprland {msg}",
            t.elapsed().as_millis()
        );
    }
}

/// What `cast_loop` is told by the event reader.
#[derive(Debug)]
pub(crate) enum Msg {
    Window {
        on: bool,
        title: String,
    },
    /// `configreloaded`: rounding and borders may have changed.
    Reload,
}

/// The `j/getprop address:<a> <prop>` requests for a window's look, in the
/// order `look` takes their replies.
pub(crate) fn look_requests(address: &str) -> [String; 3] {
    ["rounding", "rounding_power", "border_size"]
        .map(|p| format!("j/getprop address:{address} {p}"))
}

/// A window's look from the three `getprop` replies (`{"rounding": 10}`).
pub(crate) fn look(replies: &[String; 3]) -> Option<WindowLook> {
    let num = |reply: &str, key: &str| -> Option<f64> {
        serde_json::from_str::<serde_json::Value>(reply)
            .ok()?
            .get(key)?
            .as_f64()
    };
    Some(WindowLook {
        rounding: num(&replies[0], "rounding")?,
        power: num(&replies[1], "rounding_power")?,
        border: num(&replies[2], "border_size")?,
    })
}

#[cfg(test)]
mod tests {
    #[test]
    fn look_from_getprop_replies() {
        let r = [
            r#"{"rounding": 10}"#.to_string(),
            r#"{"rounding_power": 4.5}"#.to_string(),
            r#"{"border_size": 2}"#.to_string(),
        ];
        assert_eq!(
            look(&r),
            Some(WindowLook {
                rounding: 10.0,
                power: 4.5,
                border: 2.0
            })
        );
        let bad = ["window not found".to_string(), String::new(), String::new()];
        assert_eq!(look(&bad), None);
        assert_eq!(look_requests("0x1")[2], "j/getprop address:0x1 border_size");
    }

    use super::*;

    fn plain(on: bool, kind: CastKind, monitor: Option<&str>, ws: Option<&str>) -> Option<Line> {
        Some(Line::Plain(Box::new(Event::Screencast {
            on,
            kind,
            monitor: monitor.map(Into::into),
            workspace: ws.map(Into::into),
            window: None,
        })))
    }

    #[test]
    fn monitor_region_workspace() {
        assert_eq!(
            parse(b"screencastv2>>1,monitor,DP-1\n"),
            plain(true, CastKind::Monitor, Some("DP-1"), None)
        );
        assert_eq!(
            parse(b"screencastv2>>0,region,DP-2\n"),
            plain(false, CastKind::Region, Some("DP-2"), None)
        );
        assert_eq!(
            parse(b"screencastv2>>1,workspace,special:magic\n"),
            plain(true, CastKind::Workspace, None, Some("special:magic"))
        );
    }

    #[test]
    fn missing_target_is_nameless() {
        assert_eq!(
            parse(b"screencastv2>>1,monitor\n"),
            plain(true, CastKind::Monitor, None, None)
        );
        assert_eq!(
            parse(b"screencastv2>>0,region"),
            plain(false, CastKind::Region, None, None)
        );
        assert_eq!(
            parse(b"screencastv2>>1,workspace,\n"),
            plain(true, CastKind::Workspace, None, None)
        );
    }

    #[test]
    fn window_keeps_title_inside() {
        assert_eq!(
            parse(b"screencastv2>>1,window,a, b, c\n"),
            Some(Line::Window {
                on: true,
                title: "a, b, c".into()
            })
        );
    }

    #[test]
    fn garbage_and_v1_ignored() {
        assert_eq!(parse(b"screencast>>1,0\n"), None);
        assert_eq!(parse(b"screencastv2>>x\n"), None);
        assert_eq!(parse(b"screencastv2>>2,monitor,DP-1\n"), None);
        assert_eq!(
            parse(b"screencastv2>>1,foo,bar\n"),
            plain(true, CastKind::Other, None, None)
        );
    }

    const CLIENTS: &str = r#"[
        {"address":"0x1","title":"notes"},
        {"address":"0x2","title":"term"},
        {"address":"0x3","title":"term"}
    ]"#;

    #[test]
    fn resolves_unique_title_and_remembers_it() {
        let mut w = Windows::default();
        assert_eq!(
            w.resolve(true, "notes", || Some(CLIENTS.into())),
            Some("0x1".into())
        );
        // The window is gone at the stop: the start's address is used.
        assert_eq!(
            w.resolve(false, "notes", || Some("[]".into())),
            Some("0x1".into())
        );
        assert_eq!(w.resolve(false, "notes", || Some("[]".into())), None);
    }

    #[test]
    fn ambiguous_or_missing_title_is_unknown() {
        let mut w = Windows::default();
        assert_eq!(w.resolve(true, "term", || Some(CLIENTS.into())), None);
        assert_eq!(w.resolve(true, "gone", || Some(CLIENTS.into())), None);
        assert_eq!(w.resolve(true, "notes", || None), None);
        assert_eq!(w.resolve(true, "notes", || Some("not json".into())), None);
    }

    #[test]
    fn stop_with_a_new_title_looks_it_up() {
        let mut w = Windows::default();
        w.resolve(true, "notes", || Some(CLIENTS.into()));
        let renamed = r#"[{"address":"0x1","title":"notes (2)"}]"#;
        assert_eq!(
            w.resolve(false, "notes (2)", || Some(renamed.into())),
            Some("0x1".into())
        );
    }
}
