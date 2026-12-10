//! Port and adapter for what the checks read of processes: names from
//! `/proc/<pid>/comm` and this process's own cgroup, nothing else.

pub trait Procs: Send + Sync {
    fn own_pid(&self) -> u32;
    /// A process's name (`comm`).
    fn name(&self, pid: u32) -> Option<String>;
    /// The names of every running process (another polkit agent).
    fn names(&self) -> Vec<String>;
    /// The systemd unit this process runs in (`spectra.service`, or an
    /// `app-….scope` when started from Hyprland).
    fn own_unit(&self) -> Option<String>;
}

pub struct ProcFs;

fn comm(pid: &str) -> Option<String> {
    let s = std::fs::read_to_string(format!("/proc/{pid}/comm")).ok()?;
    Some(s.trim().to_string())
}

impl Procs for ProcFs {
    fn own_pid(&self) -> u32 {
        std::process::id()
    }

    fn name(&self, pid: u32) -> Option<String> {
        comm(&pid.to_string())
    }

    fn names(&self) -> Vec<String> {
        let Ok(rd) = std::fs::read_dir("/proc") else {
            return Vec::new();
        };
        rd.flatten()
            .filter_map(|e| {
                let n = e.file_name().to_string_lossy().to_string();
                n.chars().all(|c| c.is_ascii_digit()).then(|| comm(&n))?
            })
            .collect()
    }

    fn own_unit(&self) -> Option<String> {
        unit_of(&std::fs::read_to_string("/proc/self/cgroup").ok()?)
    }
}

/// The last unit in a cgroup v2 path (`0::/user.slice/…/app.slice/spectra.service`).
pub fn unit_of(cgroup: &str) -> Option<String> {
    let path = cgroup.lines().find_map(|l| l.strip_prefix("0::"))?;
    path.rsplit('/')
        .find(|s| s.ends_with(".service") || s.ends_with(".scope"))
        .map(str::to_string)
}

/// Polkit agents by process name (`comm` keeps 15 bytes).
const AGENTS: &[&str] = &[
    "polkit-gnome-au",
    "polkit-kde-auth",
    "polkit-mate-aut",
    "hyprpolkitagent",
    "lxpolkit",
    "lxqt-policykit-",
    "xfce-polkit",
    "mate-polkit",
    "soteria",
    "polkit-efl-auth",
];

/// Other polkit agents among `names`, each once.
pub fn polkit_agents(names: &[String]) -> Vec<String> {
    let mut out: Vec<String> = names
        .iter()
        .filter(|n| AGENTS.iter().any(|a| n.starts_with(a)))
        .cloned()
        .collect();
    out.sort();
    out.dedup();
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn unit_from_the_cgroup() {
        let c = "0::/user.slice/user-1000.slice/user@1000.service/app.slice/spectra.service\n";
        assert_eq!(unit_of(c).as_deref(), Some("spectra.service"));
        let s = "0::/user.slice/user-1000.slice/user@1000.service/app.slice/app-hyprland-kitty-1234.scope\n";
        assert_eq!(unit_of(s).as_deref(), Some("app-hyprland-kitty-1234.scope"));
        assert_eq!(unit_of("1:name=x:/\n"), None);
    }

    #[test]
    fn agents_by_name() {
        let ns = [
            "qs",
            "hyprpolkitagent",
            "polkit-gnome-au",
            "hyprpolkitagent",
            "bash",
        ]
        .map(String::from);
        assert_eq!(polkit_agents(&ns), ["hyprpolkitagent", "polkit-gnome-au"]);
    }
}
