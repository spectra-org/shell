//! The pairing's steps: what the agent asks and how the pairing ends
//! become pairing@1's state (`node.rs` is the node).

pub mod node;

use spectra_contracts::pairing::{Asked, Current, Step};

use crate::port::Ask;

/// A new pairing of `device`; refused while another one runs.
pub fn start(p: &mut Option<Current>, device: &str) -> bool {
    if p.as_ref().is_some_and(|x| x.step != Step::Failed) {
        return false;
    }
    *p = Some(Current {
        device: device.to_string(),
        step: Step::Working,
        passkey: None,
        error: None,
    });
    true
}

/// The agent's question; one for another device than ours is dropped.
/// Returns the `asked` event for a question (not for a cancel).
pub fn ask(p: &mut Option<Current>, a: Ask) -> Option<Asked> {
    let x = p.as_mut()?;
    let (step, passkey, device) = match a {
        Ask::Confirm { device, passkey } => (Step::Confirm, Some(passkey), Some(device)),
        Ask::Display { device, passkey } => (Step::Display, Some(passkey), Some(device)),
        Ask::Pin { device } => (Step::Pin, None, Some(device)),
        Ask::Passkey { device } => (Step::Passkey, None, Some(device)),
        Ask::Cancel => (Step::Working, None, None),
    };
    if device.as_ref().is_some_and(|d| *d != x.device) {
        return None;
    }
    x.step = step;
    x.passkey = passkey;
    device.map(|device| Asked {
        device,
        step,
        passkey,
    })
}

/// The pairing of `device` ended. Returns true when a failure is shown
/// (to be cleared later).
pub fn done(p: &mut Option<Current>, device: &str, r: Result<(), String>) -> bool {
    if p.as_ref().is_none_or(|x| x.device != device) {
        return false;
    }
    match r {
        Ok(()) => {
            *p = None;
            false
        }
        Err(e) => {
            *p = Some(Current {
                device: device.to_string(),
                step: Step::Failed,
                passkey: None,
                error: Some(short(&e)),
            });
            true
        }
    }
}

/// BlueZ's error names without the D-Bus prefix: "AuthenticationFailed".
pub fn short(e: &str) -> String {
    let e = e.trim();
    match e.find("org.bluez.Error.") {
        Some(i) => e[i + "org.bluez.Error.".len()..]
            .split([':', ' ', ','])
            .next()
            .unwrap_or(e)
            .to_string(),
        None => e.to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn errors_lose_the_prefix() {
        assert_eq!(
            short("org.bluez.Error.AuthenticationFailed: Authentication Failed"),
            "AuthenticationFailed"
        );
        assert_eq!(short("Pair timed out"), "Pair timed out");
    }

    #[test]
    fn a_question_for_another_device_is_dropped() {
        let mut p = None;
        assert!(start(&mut p, "/a"));
        assert!(!start(&mut p, "/b"), "one at a time");
        let other = Ask::Pin {
            device: "/b".into(),
        };
        assert_eq!(ask(&mut p, other), None);
        assert_eq!(p.as_ref().unwrap().step, Step::Working);
        let pin = ask(
            &mut p,
            Ask::Pin {
                device: "/a".into(),
            },
        )
        .unwrap();
        assert_eq!((pin.step, p.as_ref().unwrap().step), (Step::Pin, Step::Pin));
    }
}
