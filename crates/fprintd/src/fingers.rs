//! The fingers fprintd knows, in its own names (left hand first, thumb to
//! little finger).

pub const FINGERS: [&str; 10] = [
    "left-thumb",
    "left-index-finger",
    "left-middle-finger",
    "left-ring-finger",
    "left-little-finger",
    "right-thumb",
    "right-index-finger",
    "right-middle-finger",
    "right-ring-finger",
    "right-little-finger",
];

/// One of the ten (never fprintd's `any`).
pub fn is_finger(s: &str) -> bool {
    FINGERS.contains(&s)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ten_fingers_no_any() {
        assert!(is_finger("right-index-finger"));
        assert!(is_finger("left-thumb"));
        assert!(!is_finger("any"));
        assert!(!is_finger(""));
        assert!(!is_finger("right-index"));
    }
}
