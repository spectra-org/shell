//! The `/proc` adapter: which of your own processes hold a `/dev/video*`
//! open. Reads only the owner, the fd links and `comm`; needs no root.

use std::fs;
use std::os::unix::fs::MetadataExt;
use std::path::Path;

/// The names (`comm`) of `uid`'s processes under `root` (a procfs) with a
/// video device open, sorted and without repeats.
pub fn camera_apps(root: &Path, uid: u32) -> Vec<String> {
    let Ok(dir) = fs::read_dir(root) else {
        return Vec::new();
    };
    let mut apps: Vec<String> = dir
        .flatten()
        .filter(|e| e.file_name().to_str().is_some_and(all_digits))
        .filter(|e| e.metadata().is_ok_and(|m| m.uid() == uid))
        .filter(|e| holds_video(&e.path().join("fd")))
        .filter_map(|e| fs::read_to_string(e.path().join("comm")).ok())
        .map(|c| c.trim().to_string())
        .filter(|c| !c.is_empty())
        .collect();
    apps.sort();
    apps.dedup();
    apps
}

/// The daemon's own uid (the owner of `/proc/self`).
pub fn own_uid() -> Option<u32> {
    fs::metadata("/proc/self").ok().map(|m| m.uid())
}

fn all_digits(name: &str) -> bool {
    !name.is_empty() && name.bytes().all(|b| b.is_ascii_digit())
}

fn holds_video(fds: &Path) -> bool {
    let Ok(dir) = fs::read_dir(fds) else {
        return false;
    };
    dir.flatten().any(|fd| {
        fs::read_link(fd.path()).is_ok_and(|t| {
            t.to_str()
                .and_then(|s| s.strip_prefix("/dev/video"))
                .is_some_and(all_digits)
        })
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::os::unix::fs::symlink;

    fn proc(root: &Path, pid: &str, comm: &str, links: &[&str]) {
        let fd = root.join(pid).join("fd");
        fs::create_dir_all(&fd).unwrap();
        fs::write(root.join(pid).join("comm"), format!("{comm}\n")).unwrap();
        for (i, l) in links.iter().enumerate() {
            symlink(l, fd.join(i.to_string())).unwrap();
        }
    }

    fn uid(root: &Path) -> u32 {
        fs::metadata(root).unwrap().uid()
    }

    #[test]
    fn finds_processes_with_a_video_device_open() {
        let t = tempfile::tempdir().unwrap();
        let r = t.path();
        proc(r, "10", "zoom", &["/dev/null", "/dev/video0"]);
        proc(r, "11", "firefox", &["/dev/video2"]);
        proc(r, "12", "firefox", &["/dev/video0"]);
        proc(r, "13", "foot", &["/dev/pts/1", "/dev/video-not"]);
        proc(r, "self", "spectra", &["/dev/video0"]);
        assert_eq!(camera_apps(r, uid(r)), ["firefox", "zoom"]);
    }

    #[test]
    fn other_users_processes_do_not_count() {
        let t = tempfile::tempdir().unwrap();
        let r = t.path();
        proc(r, "10", "zoom", &["/dev/video0"]);
        assert!(camera_apps(r, uid(r) + 1).is_empty());
    }

    #[test]
    fn a_missing_root_is_nothing() {
        assert!(camera_apps(Path::new("/nonexistent/proc"), 0).is_empty());
    }
}
