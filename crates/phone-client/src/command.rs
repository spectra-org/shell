//! A shell's `phone` message as the phone service's command. A host never
//! sends an SMS command (the service refuses them anyway).

use std::path::Path;

use spectra_core::model::PhoneOp;
use spectra_phone_core::protocol::{ClientMsg, share};

/// What the service is asked, or why not; `None`: not the service's (the
/// messages window opens from here).
pub(crate) fn to_service(
    op: PhoneOp,
    device: &str,
    arg: &str,
    seq: u64,
) -> Option<Result<ClientMsg, String>> {
    let device = device.trim().to_string();
    let arg = arg.trim();
    let m = match op {
        PhoneOp::Ping => ClientMsg::Ping {
            seq,
            device,
            message: String::new(),
        },
        PhoneOp::Ring => ClientMsg::Ring { seq, device },
        PhoneOp::Share => {
            if arg.is_empty() {
                return Some(Err("nothing to send".into()));
            }
            // A path from the shell is absolute; a link stays as it is.
            match share::target(arg, Path::new("/")) {
                Ok(url) => ClientMsg::Share { seq, device, url },
                Err(e) => return Some(Err(e)),
            }
        }
        PhoneOp::Run => {
            if arg.is_empty() {
                return Some(Err("no command named".into()));
            }
            ClientMsg::Run {
                seq,
                device,
                command: arg.into(),
            }
        }
        PhoneOp::Pair => ClientMsg::Pair { seq, device },
        PhoneOp::Accept => ClientMsg::Accept { seq, device },
        PhoneOp::Reject => ClientMsg::Reject { seq, device },
        PhoneOp::Messages => return None,
    };
    Some(Ok(m))
}

/// The words for a failed command ("Find my phone: …").
pub(crate) fn what(op: PhoneOp) -> &'static str {
    match op {
        PhoneOp::Ping => "Ping",
        PhoneOp::Ring => "Find my phone",
        PhoneOp::Share => "Send to phone",
        PhoneOp::Run => "Phone command",
        PhoneOp::Pair | PhoneOp::Accept | PhoneOp::Reject => "Pairing",
        PhoneOp::Messages => "Messages",
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn maps_ops_and_refuses_empty_args() {
        assert_eq!(
            to_service(PhoneOp::Ring, " p1 ", "", 3),
            Some(Ok(ClientMsg::Ring {
                seq: 3,
                device: "p1".into()
            }))
        );
        assert_eq!(
            to_service(PhoneOp::Share, "", "https://example.org/x", 1),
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
            to_service(PhoneOp::Share, "", f.to_str().unwrap(), 2)
        else {
            panic!("a file");
        };
        assert!(
            url.starts_with("file:///") && url.ends_with("a%20b.txt"),
            "{url}"
        );
        assert!(matches!(
            to_service(PhoneOp::Share, "", "/no/such/file", 2),
            Some(Err(_))
        ));
        assert!(matches!(to_service(PhoneOp::Run, "", " ", 2), Some(Err(_))));
        assert_eq!(to_service(PhoneOp::Messages, "", "", 2), None);
        assert_eq!(
            to_service(PhoneOp::Pair, " e5f6 ", "", 4),
            Some(Ok(ClientMsg::Pair {
                seq: 4,
                device: "e5f6".into()
            }))
        );
        assert_eq!(what(PhoneOp::Pair), "Pairing");
    }
}
