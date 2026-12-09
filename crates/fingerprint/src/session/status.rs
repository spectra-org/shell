//! What one `EnrollStatus(result, done)` does to the enroll in progress.

use spectra_core::model::{EnrollError, EnrollProgress};

/// What the session does after a status.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Step {
    /// Keep scanning (a stage passed, or a retry hint).
    Go,
    /// The finger is added.
    Completed,
    /// The enroll ended without a finger.
    Ended(EnrollError),
}

/// Applies `result` to `p`: the stage, the hint (without `enroll-`), and
/// whether it ended.
pub fn apply(p: &mut EnrollProgress, result: &str, done: bool) -> Step {
    let hint = result.strip_prefix("enroll-").unwrap_or(result);
    p.hint = hint.to_string();
    p.hints = p.hints.wrapping_add(1);
    let step = match hint {
        "stage-passed" => {
            p.stage += 1;
            if p.stages > 0 {
                p.stage = p.stage.min(p.stages);
            }
            Step::Go
        }
        "completed" => {
            p.done = true;
            p.stage = p.stage.max(p.stages);
            Step::Completed
        }
        "duplicate" => {
            p.stage = 0;
            Step::Ended(EnrollError::Duplicate)
        }
        "data-full" => Step::Ended(EnrollError::DataFull),
        "disconnected" => Step::Ended(EnrollError::Disconnected),
        "failed" | "unknown-error" => Step::Ended(EnrollError::Failed),
        _ => Step::Go,
    };
    match step {
        Step::Go if done => Step::Ended(EnrollError::Failed),
        s => s,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn fresh(stages: u32) -> EnrollProgress {
        EnrollProgress {
            finger: "right-thumb".into(),
            stages,
            ..Default::default()
        }
    }

    #[test]
    fn stages_pass_then_complete() {
        let mut p = fresh(3);
        assert_eq!(apply(&mut p, "enroll-stage-passed", false), Step::Go);
        assert_eq!((p.stage, p.hint.as_str(), p.hints), (1, "stage-passed", 1));
        assert_eq!(apply(&mut p, "enroll-stage-passed", false), Step::Go);
        assert_eq!(apply(&mut p, "enroll-completed", true), Step::Completed);
        assert_eq!((p.stage, p.done), (3, true));
    }

    #[test]
    fn hints_keep_the_stage() {
        let mut p = fresh(12);
        apply(&mut p, "enroll-stage-passed", false);
        for h in [
            "enroll-retry-scan",
            "enroll-swipe-too-short",
            "enroll-too-fast",
            "enroll-finger-not-centered",
            "enroll-remove-and-retry",
        ] {
            assert_eq!(apply(&mut p, h, false), Step::Go);
            assert_eq!(p.stage, 1);
            assert_eq!(p.hint, h.trim_start_matches("enroll-"));
        }
        assert_eq!(p.hints, 6);
    }

    #[test]
    fn endings() {
        let mut p = fresh(12);
        apply(&mut p, "enroll-stage-passed", false);
        assert_eq!(
            apply(&mut p, "enroll-duplicate", true),
            Step::Ended(EnrollError::Duplicate)
        );
        assert_eq!(p.stage, 0);
        for (s, e) in [
            ("enroll-data-full", EnrollError::DataFull),
            ("enroll-disconnected", EnrollError::Disconnected),
            ("enroll-failed", EnrollError::Failed),
            ("enroll-unknown-error", EnrollError::Failed),
            ("enroll-something-new", EnrollError::Failed),
        ] {
            assert_eq!(apply(&mut fresh(12), s, true), Step::Ended(e), "{s}");
        }
        // Never more stages than the reader has.
        let mut p = fresh(1);
        apply(&mut p, "enroll-stage-passed", false);
        apply(&mut p, "enroll-stage-passed", false);
        assert_eq!(p.stage, 1);
    }
}
