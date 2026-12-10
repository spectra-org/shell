//! The pairing's steps: what the agent asks and how the pairing ends
//! become `state.radios.pairing`.

use spectra_core::model::{PairStep, Pairing};

use crate::port::Ask;

/// A new pairing of `device`; refused while another one runs.
pub fn start(p: &mut Option<Pairing>, device: &str) -> bool {
    if p.as_ref().is_some_and(|x| x.step != PairStep::Failed) {
        return false;
    }
    *p = Some(Pairing {
        device: device.to_string(),
        step: PairStep::Working,
        passkey: None,
        error: None,
    });
    true
}

/// The agent's question; one for another device than ours is dropped.
pub fn ask(p: &mut Option<Pairing>, a: Ask) {
    let Some(x) = p.as_mut() else {
        return;
    };
    let (step, passkey, device) = match a {
        Ask::Confirm { device, passkey } => (PairStep::Confirm, Some(passkey), Some(device)),
        Ask::Display { device, passkey } => (PairStep::Display, Some(passkey), Some(device)),
        Ask::Cancel => (PairStep::Working, None, None),
    };
    if device.is_some_and(|d| d != x.device) {
        return;
    }
    x.step = step;
    x.passkey = passkey;
}

/// The pairing of `device` ended. Returns true when a failure is shown
/// (to be cleared later).
pub fn done(p: &mut Option<Pairing>, device: &str, r: Result<(), String>) -> bool {
    if p.as_ref().is_none_or(|x| x.device != device) {
        return false;
    }
    match r {
        Ok(()) => {
            *p = None;
            false
        }
        Err(e) => {
            *p = Some(Pairing {
                device: device.to_string(),
                step: PairStep::Failed,
                passkey: None,
                error: Some(short(&e)),
            });
            true
        }
    }
}

/// BlueZ's error names without the D-Bus prefix: "AuthenticationFailed".
fn short(e: &str) -> String {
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
}
