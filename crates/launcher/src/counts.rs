//! Launch counts: bounded, saturating, persisted as `{"counts":{"id":N}}`.

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

pub const MAX_ID: usize = 256;
pub const MAX_APPS: usize = 2000;

#[derive(Default, Debug, Clone, PartialEq)]
pub struct Counts(BTreeMap<String, u32>);

#[derive(Serialize, Deserialize)]
struct File {
    counts: BTreeMap<String, u32>,
}

impl Counts {
    /// True if anything changed. Bad ids, new ids past the cap and saturated
    /// counts are ignored.
    pub fn bump(&mut self, app: &str) -> bool {
        if app.is_empty() || app.len() > MAX_ID {
            return false;
        }
        if let Some(n) = self.0.get_mut(app) {
            if *n == u32::MAX {
                return false;
            }
            *n += 1;
            return true;
        }
        if self.0.len() >= MAX_APPS {
            return false;
        }
        self.0.insert(app.to_owned(), 1);
        true
    }

    /// None if unparseable. Invalid ids and entries past the cap are dropped.
    pub fn load(text: &str) -> Option<Counts> {
        let file: File = serde_json::from_str(text).ok()?;
        let counts = file
            .counts
            .into_iter()
            .filter(|(k, _)| !k.is_empty() && k.len() <= MAX_ID)
            .take(MAX_APPS)
            .collect();
        Some(Counts(counts))
    }

    pub fn save(&self) -> String {
        serde_json::to_string(&File {
            counts: self.0.clone(),
        })
        .unwrap_or_default()
    }

    pub fn map(&self) -> &BTreeMap<String, u32> {
        &self.0
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bump_counts() {
        let mut c = Counts::default();
        assert!(c.bump("a"));
        assert!(c.bump("a"));
        assert!(c.bump("b"));
        let back = Counts::load(&c.save()).unwrap();
        assert_eq!(back.0.get("a"), Some(&2));
        assert_eq!(back.0.get("b"), Some(&1));
        assert_eq!(back.0.len(), 2);
    }

    #[test]
    fn bump_rejects_bad_ids() {
        let mut c = Counts::default();
        assert!(!c.bump(""));
        assert!(!c.bump(&"x".repeat(MAX_ID + 1)));
        assert!(c.0.is_empty());
        assert!(c.bump(&"x".repeat(MAX_ID)));
    }

    #[test]
    fn bump_caps_distinct_apps() {
        let mut c = Counts::default();
        for i in 0..MAX_APPS {
            assert!(c.bump(&format!("app{i}")));
        }
        assert!(!c.bump("new"));
        assert!(c.bump("app0"));
        assert_eq!(c.0.len(), MAX_APPS);
    }

    #[test]
    fn bump_saturates() {
        let mut c = Counts::load(&format!("{{\"counts\":{{\"a\":{}}}}}", u32::MAX)).unwrap();
        assert!(!c.bump("a"));
        assert_eq!(c.0["a"], u32::MAX);
    }

    #[test]
    fn load_sanitises_ids_and_cap() {
        let mut entries: Vec<String> = (0..MAX_APPS + 50).map(|i| format!("\"a{i}\":1")).collect();
        entries.push(format!("\"{}\":1", "x".repeat(MAX_ID + 1)));
        let c = Counts::load(&format!("{{\"counts\":{{{}}}}}", entries.join(","))).unwrap();
        assert!(c.map().len() <= MAX_APPS);
        assert!(c.map().keys().all(|k| k.len() <= MAX_ID));
    }

    #[test]
    fn load_rejects_garbage() {
        assert!(Counts::load("nope").is_none());
        assert!(Counts::load("{\"counts\":{}}").unwrap().0.is_empty());
    }
}
