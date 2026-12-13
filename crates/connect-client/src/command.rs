//! A shell's `connect` message as the connect service's command. A host never
//! sends an SMS command (the service refuses them anyway).

use std::path::Path;

use spectra_connect_core::protocol::{ClientMsg, share};
use spectra_core::model::ConnectOp;

/// What the service is asked, or why not; `None`: not the service's (the
/// window opens from here, `window_args`).
pub(crate) fn to_service(
    op: ConnectOp,
    device: &str,
    arg: &str,
    seq: u64,
) -> Option<Result<ClientMsg, String>> {
    let device = device.trim().to_string();
    let arg = arg.trim();
    let m = match op {
        ConnectOp::Ping => ClientMsg::Ping {
            seq,
            device,
            message: String::new(),
        },
        ConnectOp::Ring => ClientMsg::Ring { seq, device },
        // Nothing named: the desktop's file chooser (the portal) picks files.
        ConnectOp::Share if arg.is_empty() => ClientMsg::SendPick {
            seq,
            device,
            parent: String::new(),
        },
        ConnectOp::Share => {
            // A path from the shell is absolute; a link stays as it is.
            match share::target(arg, Path::new("/")) {
                Ok(url) => ClientMsg::Share { seq, device, url },
                Err(e) => return Some(Err(e)),
            }
        }
        ConnectOp::Run => {
            if arg.is_empty() {
                return Some(Err("no command named".into()));
            }
            ClientMsg::Run {
                seq,
                device,
                command: arg.into(),
            }
        }
        ConnectOp::Pair => ClientMsg::Pair { seq, device },
        ConnectOp::Accept => ClientMsg::Accept { seq, device },
        ConnectOp::Reject => ClientMsg::Reject { seq, device },
        ConnectOp::Unpair if device.is_empty() => return Some(Err("no device named".into())),
        ConnectOp::Unpair => ClientMsg::Unpair { seq, device },
        ConnectOp::Refresh => ClientMsg::Refresh { seq },
        ConnectOp::Messages | ConnectOp::Open => return None,
    };
    Some(Ok(m))
}

/// `spectra-connect`'s words for the window: `messages [device]`, or
/// `app open [device] [--page <page>]`.
pub(crate) fn window_args(op: ConnectOp, device: &str, arg: &str) -> Vec<String> {
    let device = device.trim();
    let mut a: Vec<String> = match op {
        ConnectOp::Messages => vec!["messages".into()],
        _ => vec!["app".into(), "open".into()],
    };
    if !device.is_empty() {
        a.push(device.into());
    }
    let page = arg.trim();
    if op == ConnectOp::Open && !page.is_empty() {
        a.extend(["--page".into(), page.into()]);
    }
    a
}

/// The words for a failed command ("Find my phone: …").
pub(crate) fn what(op: ConnectOp) -> &'static str {
    match op {
        ConnectOp::Ping => "Ping",
        ConnectOp::Ring => "Find my phone",
        ConnectOp::Share => "Send to device",
        ConnectOp::Run => "Run command",
        ConnectOp::Pair | ConnectOp::Accept | ConnectOp::Reject | ConnectOp::Unpair => "Pairing",
        ConnectOp::Refresh => "Refresh",
        ConnectOp::Messages => "Messages",
        ConnectOp::Open => "Connect",
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn maps_ops_and_refuses_empty_args() {
        assert_eq!(
            to_service(ConnectOp::Ring, " p1 ", "", 3),
            Some(Ok(ClientMsg::Ring {
                seq: 3,
                device: "p1".into()
            }))
        );
        assert_eq!(
            to_service(ConnectOp::Share, "", "https://example.org/x", 1),
            Some(Ok(ClientMsg::Share {
                seq: 1,
                device: String::new(),
                url: "https://example.org/x".into()
            }))
        );
        let t = tempfile::tempdir().unwrap();
        let f = t.path().join("a b.txt");
        std::fs::write(&f, "x").unwrap();
        let Some(Ok(ClientMsg::Share { url, .. })) =
            to_service(ConnectOp::Share, "", f.to_str().unwrap(), 2)
        else {
            panic!("a file");
        };
        assert!(
            url.starts_with("file:///") && url.ends_with("a%20b.txt"),
            "{url}"
        );
        assert!(matches!(
            to_service(ConnectOp::Share, "", "/no/such/file", 2),
            Some(Err(_))
        ));
        assert_eq!(
            to_service(ConnectOp::Share, "p1", " ", 5),
            Some(Ok(ClientMsg::SendPick {
                seq: 5,
                device: "p1".into(),
                parent: String::new()
            })),
            "nothing named: the file chooser"
        );
        assert!(matches!(
            to_service(ConnectOp::Run, "", " ", 2),
            Some(Err(_))
        ));
        assert_eq!(to_service(ConnectOp::Messages, "", "", 2), None);
        assert_eq!(
            to_service(ConnectOp::Pair, " e5f6 ", "", 4),
            Some(Ok(ClientMsg::Pair {
                seq: 4,
                device: "e5f6".into()
            }))
        );
        assert_eq!(what(ConnectOp::Pair), "Pairing");
        assert_eq!(
            to_service(ConnectOp::Unpair, " p1 ", "", 6),
            Some(Ok(ClientMsg::Unpair {
                seq: 6,
                device: "p1".into()
            }))
        );
        assert!(
            matches!(to_service(ConnectOp::Unpair, " ", "", 6), Some(Err(_))),
            "never the default device"
        );
        assert_eq!(what(ConnectOp::Unpair), "Pairing");
        assert_eq!(
            to_service(ConnectOp::Refresh, "", "", 7),
            Some(Ok(ClientMsg::Refresh { seq: 7 }))
        );
        assert_eq!(to_service(ConnectOp::Open, "", "", 2), None);
        let w = |op, d, a| window_args(op, d, a).join(" ");
        assert_eq!(w(ConnectOp::Messages, " p1 ", ""), "messages p1");
        assert_eq!(w(ConnectOp::Messages, "", ""), "messages");
        assert_eq!(w(ConnectOp::Open, "", ""), "app open");
        assert_eq!(
            w(ConnectOp::Open, "p1", "settings"),
            "app open p1 --page settings"
        );
    }
}
