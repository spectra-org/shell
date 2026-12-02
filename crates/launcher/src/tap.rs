//! The SUPER tap: whether a bare SUPER press and release toggles the
//! launcher. Hyprland already drops the release after another key or a
//! click while SUPER was held (its release bind is shadowed); this adds the
//! hold time, an explicit interrupt and the fullscreen rule. One per client.

use std::time::{Duration, Instant};

use spectra_core::model::{SuperTap, SuperTapWhen, TapEvent};

#[derive(Debug, Default)]
pub struct Tap {
    down: Option<Instant>,
    interrupted: bool,
}

impl Tap {
    /// Feeds one event; true when the launcher should toggle.
    pub fn on(&mut self, ev: TapEvent, now: Instant, fullscreen: bool, cfg: &SuperTap) -> bool {
        match ev {
            TapEvent::Down => {
                self.down = Some(now);
                self.interrupted = false;
                false
            }
            // Only while SUPER is down: a stray interrupt (a catch-all bind
            // fires on every key) must not eat the next tap.
            TapEvent::Interrupt => {
                if self.down.is_some() {
                    self.interrupted = true;
                }
                false
            }
            TapEvent::Up => {
                let down = self.down.take();
                let interrupted = std::mem::take(&mut self.interrupted);
                // No press seen (only the release bind): no hold limit.
                let quick = down.is_none_or(|d| {
                    now.saturating_duration_since(d) <= Duration::from_millis(cfg.hold_ms.into())
                });
                !interrupted && quick && allowed(cfg.when, fullscreen)
            }
        }
    }
}

fn allowed(when: SuperTapWhen, fullscreen: bool) -> bool {
    match when {
        SuperTapWhen::Off => false,
        SuperTapWhen::Always => true,
        SuperTapWhen::NotFullscreen => !fullscreen,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use TapEvent::*;

    fn cfg(when: SuperTapWhen) -> SuperTap {
        SuperTap { when, hold_ms: 400 }
    }

    fn ms(t: Instant, n: u64) -> Instant {
        t + Duration::from_millis(n)
    }

    #[test]
    fn a_quick_tap_toggles() {
        let (mut tap, t, c) = (Tap::default(), Instant::now(), SuperTap::default());
        assert!(!tap.on(Down, t, false, &c));
        assert!(tap.on(Up, ms(t, 120), false, &c));
    }

    #[test]
    fn an_interrupt_while_held_cancels_once() {
        let (mut tap, t, c) = (Tap::default(), Instant::now(), SuperTap::default());
        tap.on(Down, t, false, &c);
        tap.on(Interrupt, ms(t, 50), false, &c);
        assert!(!tap.on(Up, ms(t, 100), false, &c));
        tap.on(Down, ms(t, 500), false, &c);
        assert!(
            tap.on(Up, ms(t, 600), false, &c),
            "the next tap counts again"
        );
    }

    #[test]
    fn an_interrupt_without_super_down_is_ignored() {
        let (mut tap, t, c) = (Tap::default(), Instant::now(), SuperTap::default());
        tap.on(Interrupt, t, false, &c);
        tap.on(Down, ms(t, 10), false, &c);
        assert!(tap.on(Up, ms(t, 100), false, &c));
        tap.on(Interrupt, ms(t, 200), false, &c);
        assert!(tap.on(Up, ms(t, 300), false, &c), "release bind alone");
    }

    #[test]
    fn a_long_hold_is_no_tap() {
        let (mut tap, t, c) = (Tap::default(), Instant::now(), SuperTap::default());
        tap.on(Down, t, false, &c);
        assert!(tap.on(Up, ms(t, 400), false, &c), "the limit itself counts");
        tap.on(Down, ms(t, 1000), false, &c);
        assert!(!tap.on(Up, ms(t, 1401), false, &c));
    }

    #[test]
    fn a_release_without_a_press_has_no_hold_limit() {
        let (mut tap, t, c) = (Tap::default(), Instant::now(), SuperTap::default());
        assert!(tap.on(Up, t, false, &c));
        // A press whose release Hyprland dropped (SUPER + key) is replaced
        // by the next press.
        tap.on(Down, ms(t, 100), false, &c);
        tap.on(Down, ms(t, 5000), false, &c);
        assert!(tap.on(Up, ms(t, 5100), false, &c));
    }

    #[test]
    fn fullscreen_rule() {
        let t = Instant::now();
        for (when, fullscreen, want) in [
            (SuperTapWhen::Off, false, false),
            (SuperTapWhen::Always, true, true),
            (SuperTapWhen::NotFullscreen, true, false),
            (SuperTapWhen::NotFullscreen, false, true),
        ] {
            let mut tap = Tap::default();
            tap.on(Down, t, fullscreen, &cfg(when));
            assert_eq!(
                tap.on(Up, ms(t, 50), fullscreen, &cfg(when)),
                want,
                "{when:?} fullscreen={fullscreen}"
            );
        }
    }
}
