//! The user's marks, kept in `games.json` in the state dir.
//! Classes compare case-insensitively and are kept as the user gave them.

use std::path::{Path, PathBuf};

use spectra_core::model::GameMarks;

pub struct Marks {
    path: Option<PathBuf>,
    pub data: GameMarks,
}

fn has(list: &[String], class: &str) -> bool {
    list.iter().any(|c| c.eq_ignore_ascii_case(class))
}

fn drop(list: &mut Vec<String>, class: &str) {
    list.retain(|c| !c.eq_ignore_ascii_case(class));
}

impl Marks {
    /// A missing file is no marks; an unreadable or broken one is logged and
    /// treated as none (it is replaced on the next change).
    pub fn load(path: Option<PathBuf>) -> Marks {
        let data = path
            .as_deref()
            .and_then(|p| match std::fs::read_to_string(p) {
                Ok(s) => serde_json::from_str(&s)
                    .map_err(|e| eprintln!("gaming: ignoring {}: {e}", p.display()))
                    .ok(),
                Err(e) if e.kind() == std::io::ErrorKind::NotFound => None,
                Err(e) => {
                    eprintln!("gaming: cannot read {}: {e}", p.display());
                    None
                }
            })
            .unwrap_or_default();
        Marks { path, data }
    }

    pub fn is_marked(&self, class: &str) -> bool {
        has(&self.data.marked, class)
    }

    pub fn is_unmarked(&self, class: &str) -> bool {
        has(&self.data.unmarked, class)
    }

    pub fn mark(&mut self, classes: &[String]) {
        for c in classes {
            drop(&mut self.data.unmarked, c);
            if !self.is_marked(c) {
                self.data.marked.push(c.clone());
            }
        }
        self.save();
    }

    pub fn unmark(&mut self, classes: &[String]) {
        for c in classes {
            drop(&mut self.data.marked, c);
            if !self.is_unmarked(c) {
                self.data.unmarked.push(c.clone());
            }
        }
        self.save();
    }

    pub fn reset(&mut self, classes: &[String]) {
        for c in classes {
            drop(&mut self.data.marked, c);
            drop(&mut self.data.unmarked, c);
        }
        self.save();
    }

    fn save(&self) {
        let Some(p) = &self.path else { return };
        let json = serde_json::to_string_pretty(&self.data).expect("serializable");
        if let Err(e) = spectra_core::fsutil::write_atomic(p, &json) {
            eprintln!("gaming: cannot write {}: {e}", Path::display(p));
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn s(v: &[&str]) -> Vec<String> {
        v.iter().map(|x| x.to_string()).collect()
    }

    #[test]
    fn mark_unmark_reset_persist() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("spectra/games.json");
        let mut m = Marks::load(Some(p.clone()));
        assert_eq!(m.data, GameMarks::default());
        m.mark(&s(&["Vintagestory", "a"]));
        m.mark(&s(&["vintagestory"]));
        assert_eq!(m.data.marked, s(&["Vintagestory", "a"]));
        m.unmark(&s(&["A", "b"]));
        assert_eq!(m.data.marked, s(&["Vintagestory"]));
        assert_eq!(m.data.unmarked, s(&["A", "b"]));
        assert!(m.is_unmarked("a") && m.is_marked("VINTAGESTORY"));
        m.reset(&s(&["b"]));
        let again = Marks::load(Some(p));
        assert_eq!(again.data.marked, s(&["Vintagestory"]));
        assert_eq!(again.data.unmarked, s(&["A"]));
    }

    #[test]
    fn broken_file_is_no_marks() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("games.json");
        std::fs::write(&p, "{nope").unwrap();
        assert_eq!(Marks::load(Some(p)).data, GameMarks::default());
        assert_eq!(Marks::load(None).data, GameMarks::default());
    }

    #[test]
    fn file_shape() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("games.json");
        Marks::load(Some(p.clone())).unmark(&s(&["steam"]));
        let v: serde_json::Value =
            serde_json::from_str(&std::fs::read_to_string(p).unwrap()).unwrap();
        assert_eq!(v, serde_json::json!({"marked": [], "unmarked": ["steam"]}));
    }
}
