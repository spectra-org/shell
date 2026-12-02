use std::path::{Path, PathBuf};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct CpuTimes {
    pub idle: u64,
    pub total: u64,
}

/// Reads the aggregate `cpu ` line; idle = idle + iowait; total = first 8 fields.
pub fn parse_cpu(proc_stat: &str) -> Option<CpuTimes> {
    let line = proc_stat.lines().find(|l| l.starts_with("cpu "))?;
    let fields: Vec<u64> = line
        .split_whitespace()
        .skip(1)
        .map(|f| f.parse().ok())
        .collect::<Option<_>>()?;
    if fields.len() < 5 {
        return None;
    }
    Some(CpuTimes {
        idle: fields[3] + fields[4],
        // guest/guest_nice (fields 8, 9) are already inside user/nice.
        total: fields.iter().take(8).sum(),
    })
}

/// `None` when no time elapsed between the samples.
pub fn cpu_percent(prev: CpuTimes, now: CpuTimes) -> Option<f32> {
    let total = now.total.checked_sub(prev.total).filter(|t| *t > 0)?;
    let idle = now.idle.saturating_sub(prev.idle).min(total);
    Some((total - idle) as f32 / total as f32 * 100.0)
}

fn meminfo_kb(meminfo: &str, key: &str) -> Option<f64> {
    meminfo
        .lines()
        .find_map(|l| l.strip_prefix(key)?.strip_prefix(':'))?
        .split_whitespace()
        .next()?
        .parse()
        .ok()
}

pub fn parse_ram(meminfo: &str) -> Option<f32> {
    let total = meminfo_kb(meminfo, "MemTotal")?;
    let avail = meminfo_kb(meminfo, "MemAvailable")?;
    if total <= 0.0 {
        return None;
    }
    Some(((total - avail) / total * 100.0) as f32)
}

pub fn read_busy(card: &Path) -> Option<f32> {
    std::fs::read_to_string(card.join("device/gpu_busy_percent"))
        .ok()?
        .trim()
        .parse()
        .ok()
}

fn vram_total(card: &Path) -> u64 {
    std::fs::read_to_string(card.join("device/mem_info_vram_total"))
        .ok()
        .and_then(|s| s.trim().parse().ok())
        .unwrap_or(0)
}

/// `card` + digits only (not connector dirs like `card1-DP-1`) -> the number.
fn card_number(name: &str) -> Option<u32> {
    let digits = name.strip_prefix("card")?;
    if digits.is_empty() || !digits.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    digits.parse().ok()
}

/// Why the override cannot be used, or `None` when it can.
pub fn override_problem(drm_root: &Path, name: &str) -> Option<&'static str> {
    if card_number(name).is_none() {
        return Some("not of the form card<N>");
    }
    if read_busy(&drm_root.join(name)).is_none() {
        return Some("no gpu_busy_percent");
    }
    None
}

/// The configured card if usable, else the card with the most VRAM
/// (ties: lowest card number) that exposes `gpu_busy_percent`.
pub fn pick_card(drm_root: &Path, override_: Option<&str>) -> Option<PathBuf> {
    if let Some(name) = override_ {
        let p = drm_root.join(name);
        if card_number(name).is_some() && read_busy(&p).is_some() {
            return Some(p);
        }
    }
    std::fs::read_dir(drm_root)
        .ok()?
        .filter_map(|e| e.ok())
        .filter_map(|e| Some((card_number(&e.file_name().to_string_lossy())?, e.path())))
        .filter(|(_, p)| read_busy(p).is_some())
        .max_by_key(|(n, p)| (vram_total(p), std::cmp::Reverse(*n)))
        .map(|(_, p)| p)
}

/// `gpu_busy_percent` of the picked card.
pub fn read_gpu(drm_root: &Path, override_: Option<&str>) -> Option<f32> {
    read_busy(&pick_card(drm_root, override_)?)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_cpu_line() {
        let s = "cpu  100 0 50 800 50 0 0 0 0 0\ncpu0 1 1 1 1 1 1 1 1 1 1\n";
        assert_eq!(
            parse_cpu(s),
            Some(CpuTimes {
                idle: 850,
                total: 1000
            })
        );
    }

    #[test]
    fn cpu_total_excludes_guest_columns() {
        // guest (999) and guest_nice (999) are already counted in user/nice.
        let s = "cpu  100 0 50 800 50 0 0 0 999 999\n";
        assert_eq!(
            parse_cpu(s),
            Some(CpuTimes {
                idle: 850,
                total: 1000
            })
        );
    }

    #[test]
    fn cpu_percent_from_delta() {
        let prev = CpuTimes {
            idle: 850,
            total: 1000,
        };
        let now = CpuTimes {
            idle: 900,
            total: 1100,
        };
        assert_eq!(cpu_percent(prev, now), Some(50.0));
    }

    #[test]
    fn cpu_percent_zero_delta_none() {
        let t = CpuTimes { idle: 1, total: 2 };
        assert_eq!(cpu_percent(t, t), None);
    }

    #[test]
    fn parses_ram() {
        let s = "MemTotal: 1000 kB\nMemFree: 100 kB\nMemAvailable: 600 kB\n";
        assert_eq!(parse_ram(s), Some(40.0));
    }

    #[test]
    fn ram_missing_field_none() {
        assert_eq!(parse_ram("MemTotal: 1000 kB\n"), None);
    }

    fn card(root: &Path, name: &str, busy: &str, vram: Option<&str>) {
        let dev = root.join(name).join("device");
        std::fs::create_dir_all(&dev).unwrap();
        std::fs::write(dev.join("gpu_busy_percent"), busy).unwrap();
        if let Some(v) = vram {
            std::fs::write(dev.join("mem_info_vram_total"), v).unwrap();
        }
    }

    fn two_cards() -> tempfile::TempDir {
        let d = tempfile::tempdir().unwrap();
        card(d.path(), "card0", "0\n", Some("536870912\n"));
        card(d.path(), "card1", "37\n", Some("17179869184\n"));
        // Connector dir with plausible-looking files must still be ignored.
        card(d.path(), "card1-DP-1", "99\n", Some("99999999999999\n"));
        d
    }

    #[test]
    fn picks_card_with_most_vram() {
        let d = two_cards();
        assert_eq!(read_gpu(d.path(), None), Some(37.0));
    }

    #[test]
    fn override_used() {
        let d = two_cards();
        assert_eq!(read_gpu(d.path(), Some("card0")), Some(0.0));
    }

    #[test]
    fn override_missing_falls_back() {
        let d = two_cards();
        assert_eq!(read_gpu(d.path(), Some("card9")), Some(37.0));
    }

    #[test]
    fn card_without_vram_file_still_usable() {
        let d = tempfile::tempdir().unwrap();
        card(d.path(), "card0", "12\n", None);
        assert_eq!(read_gpu(d.path(), None), Some(12.0));
    }

    #[test]
    fn numeric_tie_break() {
        let d = tempfile::tempdir().unwrap();
        card(d.path(), "card10", "10\n", Some("100\n"));
        card(d.path(), "card2", "2\n", Some("100\n"));
        assert_eq!(read_gpu(d.path(), None), Some(2.0));
    }

    #[test]
    fn gpu_missing_none() {
        let d = tempfile::tempdir().unwrap();
        assert_eq!(read_gpu(d.path(), None), None);
    }

    #[test]
    fn override_problem_reported_for_bad_only() {
        let d = two_cards();
        std::fs::create_dir_all(d.path().join("card5")).unwrap();
        assert_eq!(override_problem(d.path(), "card0"), None);
        assert_eq!(
            override_problem(d.path(), "card9"),
            Some("no gpu_busy_percent")
        );
        assert_eq!(
            override_problem(d.path(), "card1-DP-1"),
            Some("not of the form card<N>")
        );
    }

    #[test]
    fn override_without_busy_file_falls_back() {
        let d = two_cards();
        std::fs::create_dir_all(d.path().join("card5/device")).unwrap();
        assert_eq!(read_gpu(d.path(), Some("card5")), Some(37.0));
        assert_eq!(
            override_problem(d.path(), "card5"),
            Some("no gpu_busy_percent")
        );
    }
}
