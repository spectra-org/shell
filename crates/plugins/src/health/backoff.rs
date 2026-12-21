//! Restarts with backoff, the same for every tier: 1, 5, 10, 30, 60 s, then
//! the plugin stops until a restart by hand.

use std::time::Duration;

/// The waits before each try; their count is the tries.
pub const DELAYS_S: [u64; 5] = [1, 5, 10, 30, 60];

/// A run this long without a failure starts the count again.
pub const STABLE: Duration = Duration::from_secs(60);

#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Backoff {
    tries: u32,
}

impl Backoff {
    pub fn max_tries() -> u32 {
        DELAYS_S.len() as u32
    }

    pub fn tries(&self) -> u32 {
        self.tries
    }

    /// A failure: the wait before the next try, or `None`: give up.
    pub fn fail(&mut self) -> Option<Duration> {
        let d = DELAYS_S.get(self.tries as usize).copied()?;
        self.tries += 1;
        Some(Duration::from_secs(d))
    }

    /// A good run (or a restart by hand): the count starts again.
    pub fn reset(&mut self) {
        self.tries = 0;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn backs_off_then_gives_up_until_reset() {
        let mut b = Backoff::default();
        let waits: Vec<u64> = std::iter::from_fn(|| b.fail().map(|d| d.as_secs())).collect();
        assert_eq!(waits, [1, 5, 10, 30, 60]);
        assert_eq!(b.tries(), Backoff::max_tries());
        assert_eq!(b.fail(), None);
        b.reset();
        assert_eq!(b.fail(), Some(Duration::from_secs(1)));
    }
}
