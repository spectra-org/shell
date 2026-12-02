use std::collections::BTreeSet;

use spectra_core::model::CastKind;

/// One running share as Hyprland names it.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord)]
enum Target {
    Monitor(String),
    /// Region shares apart from monitor ones: Vesktop's region share runs a
    /// monitor stream and a region stream on the same monitor, and the
    /// monitor one stops first while the region share goes on.
    Region(String),
    /// Workspace shares by name (Hyprland 0.57).
    Workspace(String),
    /// Window shares by address, when the adapter knew it.
    Window(String),
    /// A window share whose window is not known.
    UnknownWindow,
    /// A monitor, region or workspace share without a name (009 fail-safe).
    Nameless,
    Other,
}

impl Target {
    fn of(kind: CastKind, name: Option<&str>) -> Self {
        let name = name.filter(|m| !m.is_empty()).map(str::to_string);
        match (kind, name) {
            (CastKind::Window, Some(a)) => Self::Window(a),
            (CastKind::Window, None) => Self::UnknownWindow,
            (CastKind::Other, _) => Self::Other,
            (_, None) => Self::Nameless,
            (CastKind::Monitor, Some(n)) => Self::Monitor(n),
            (CastKind::Region, Some(n)) => Self::Region(n),
            (CastKind::Workspace, Some(n)) => Self::Workspace(n),
        }
    }

    fn is_window(&self) -> bool {
        matches!(self, Self::Window(_) | Self::UnknownWindow)
    }
}

/// Undebounced truth about which shares are on right now.
///
/// Hyprland 0.57 says "stopped" for a share that only sent no frame for
/// 500 ms (`m_shareStopTimer` in ScreenshareSession.cpp: a still screen),
/// and "started" again with the next frame; a real end after that sends
/// nothing more. So a stop only marks a share `stale`; it ends when a count
/// of xdg-desktop-portal-hyprland's PipeWire streams taken after the stop
/// (`portal::watch`) leaves no room for it, or at once while no count is
/// known (no pw-dump).
#[derive(Default, Debug)]
pub struct Raw {
    live: BTreeSet<Target>,
    /// Stopped but maybe still running, oldest first.
    stale: Vec<Target>,
    /// Running portal streams; `None` while there is no count.
    streams: Option<u32>,
    /// A stop came after the last count: its share stays (stale) until the
    /// next count says whether its stream still runs.
    pending: bool,
}

/// What exactly is shared (sorted): whole monitors, monitors with a region,
/// workspaces, window addresses.
#[derive(Debug, Default, PartialEq)]
pub struct Detail {
    pub full: Vec<String>,
    pub regions: Vec<String>,
    pub workspaces: Vec<String>,
    pub windows: Vec<String>,
}

impl Raw {
    /// `name`: the monitor (monitor, region), the workspace (workspace) or
    /// the window's address (window); `None` when not known.
    pub fn apply(&mut self, on: bool, kind: CastKind, name: Option<&str>) {
        let t = Target::of(kind, name);
        if on {
            self.stale.retain(|s| *s != t);
            self.live.insert(t);
        } else if t.is_window() && !self.live.contains(&t) {
            // A stop naming no known window ends every window share (it
            // can't be told which; 009 "share is share").
            let windows: Vec<Target> = self
                .live
                .iter()
                .filter(|w| w.is_window())
                .cloned()
                .collect();
            for w in windows {
                self.live.remove(&w);
                self.stale.push(w);
            }
        } else if self.live.remove(&t) {
            self.stale.push(t);
        }
        if !on && self.streams.is_some() {
            self.pending = true;
        }
        self.prune();
    }

    /// A count of running portal streams (`None`: not known).
    pub fn set_streams(&mut self, streams: Option<u32>) {
        self.streams = streams;
        self.pending = false;
        self.prune();
    }

    /// Keeps only as many stale shares as there are streams left over; none
    /// go while a stop waits for its count.
    fn prune(&mut self) {
        if self.pending {
            return;
        }
        let room = match self.streams {
            None => 0,
            Some(n) => (n as usize).saturating_sub(self.live.len()),
        };
        while self.stale.len() > room {
            self.stale.remove(0);
        }
    }

    fn all(&self) -> impl Iterator<Item = &Target> {
        self.live.iter().chain(self.stale.iter())
    }

    /// A share is on while Hyprland named one, or while the portal runs more
    /// streams than Spectra knows targets for: after a target
    /// switch Hyprland says nothing about the new target until its first
    /// frame, and a still window may send none for a long time.
    pub fn active(&self) -> bool {
        self.all().next().is_some() || self.unnamed_streams()
    }

    pub fn unnamed_streams(&self) -> bool {
        self.streams.unwrap_or(0) as usize > self.live.len() + self.stale.len()
    }

    /// One line for `SPECTRA_SHARE_DEBUG` (targets: monitor and workspace
    /// names, window addresses; never titles).
    pub fn debug(&self) -> String {
        format!(
            "live {:?} stale {:?} streams {:?}",
            self.live, self.stale, self.streams
        )
    }

    /// Shared monitor names (sorted, monitor and region shares together) and
    /// whether a window share is on.
    pub fn shared(&self) -> (Vec<String>, bool) {
        let mut names = BTreeSet::new();
        let mut window = false;
        for t in self.all() {
            match t {
                Target::Monitor(n) | Target::Region(n) => {
                    names.insert(n.clone());
                }
                t if t.is_window() => window = true,
                _ => {}
            }
        }
        (names.into_iter().collect(), window)
    }

    pub fn detail(&self) -> Detail {
        let (mut full, mut regions, mut workspaces, mut windows) = (
            BTreeSet::new(),
            BTreeSet::new(),
            BTreeSet::new(),
            BTreeSet::new(),
        );
        for t in self.all() {
            match t {
                Target::Monitor(n) => full.insert(n.clone()),
                Target::Region(n) => regions.insert(n.clone()),
                Target::Workspace(n) => workspaces.insert(n.clone()),
                Target::Window(a) => windows.insert(a.clone()),
                _ => false,
            };
        }
        Detail {
            regions: regions.difference(&full).cloned().collect(),
            full: full.into_iter().collect(),
            workspaces: workspaces.into_iter().collect(),
            windows: windows.into_iter().collect(),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn overlap_monitor_and_window() {
        let mut r = Raw::default();
        r.apply(true, CastKind::Monitor, Some("DP-1"));
        r.apply(true, CastKind::Window, None);
        r.apply(false, CastKind::Monitor, Some("DP-1"));
        assert!(r.active());
        assert_eq!(r.shared(), (vec![], true));
        r.apply(false, CastKind::Window, None);
        assert!(!r.active());
    }

    #[test]
    fn monitors_are_sorted_and_deduplicated() {
        let mut r = Raw::default();
        r.apply(true, CastKind::Monitor, Some("DP-3"));
        r.apply(true, CastKind::Monitor, Some("DP-1"));
        r.apply(true, CastKind::Monitor, Some("DP-3"));
        assert_eq!(r.shared(), (vec!["DP-1".into(), "DP-3".into()], false));
    }

    #[test]
    fn unknown_stop_is_noop() {
        let mut r = Raw::default();
        r.apply(false, CastKind::Monitor, Some("DP-1"));
        r.apply(false, CastKind::Window, None);
        assert!(!r.active());
        assert_eq!(r.shared(), (vec![], false));
    }

    #[test]
    fn nameless_monitor_share_counts() {
        let mut r = Raw::default();
        r.apply(true, CastKind::Monitor, None);
        assert!(r.active());
        assert_eq!(r.shared(), (vec![], false));
        r.apply(false, CastKind::Monitor, None);
        assert!(!r.active());
        r.apply(true, CastKind::Region, Some(""));
        assert!(r.active());
        r.apply(false, CastKind::Region, Some(""));
        assert!(!r.active());
    }

    #[test]
    fn region_counts_as_monitor() {
        let mut r = Raw::default();
        r.apply(true, CastKind::Region, Some("DP-1"));
        assert_eq!(r.shared(), (vec!["DP-1".into()], false));
        r.apply(false, CastKind::Region, Some("DP-1"));
        assert_eq!(r.shared(), (vec![], false));
    }

    #[test]
    fn region_and_monitor_same_name() {
        // Vesktop's region share: the monitor stream stops while the region
        // stream goes on.
        let mut r = Raw::default();
        r.apply(true, CastKind::Monitor, Some("DP-1"));
        r.apply(true, CastKind::Region, Some("DP-1"));
        assert_eq!(r.shared(), (vec!["DP-1".into()], false));
        r.apply(false, CastKind::Monitor, Some("DP-1"));
        assert!(r.active());
        assert_eq!(r.shared(), (vec!["DP-1".into()], false));
        r.apply(false, CastKind::Region, Some("DP-1"));
        assert!(!r.active());
    }

    #[test]
    fn other_kind_is_active() {
        let mut r = Raw::default();
        r.apply(true, CastKind::Other, None);
        assert!(r.active());
        assert_eq!(r.shared(), (vec![], false));
        r.apply(false, CastKind::Other, None);
        assert!(!r.active());
    }

    #[test]
    fn detail_splits_monitor_region_workspace_window() {
        let mut r = Raw::default();
        r.apply(true, CastKind::Monitor, Some("DP-1"));
        r.apply(true, CastKind::Region, Some("DP-2"));
        r.apply(true, CastKind::Region, Some("DP-1"));
        r.apply(true, CastKind::Workspace, Some("3"));
        r.apply(true, CastKind::Window, Some("0x55aa"));
        assert_eq!(
            r.detail(),
            Detail {
                full: vec!["DP-1".into()],
                regions: vec!["DP-2".into()],
                workspaces: vec!["3".into()],
                windows: vec!["0x55aa".into()],
            }
        );
        assert_eq!(r.shared(), (vec!["DP-1".into(), "DP-2".into()], true));
    }

    #[test]
    fn workspace_share_is_active_and_ends() {
        let mut r = Raw::default();
        r.apply(true, CastKind::Workspace, Some("magic"));
        assert!(r.active());
        assert_eq!(r.shared(), (vec![], false));
        r.apply(false, CastKind::Workspace, Some("magic"));
        assert!(!r.active());
        r.apply(true, CastKind::Workspace, None);
        assert!(r.active());
        r.apply(false, CastKind::Workspace, None);
        assert!(!r.active());
    }

    #[test]
    fn two_windows_end_one_by_one() {
        let mut r = Raw::default();
        r.apply(true, CastKind::Window, Some("0x1"));
        r.apply(true, CastKind::Window, Some("0x2"));
        r.apply(false, CastKind::Window, Some("0x1"));
        assert_eq!(r.detail().windows, vec!["0x2".to_string()]);
        assert!(r.active());
        r.apply(false, CastKind::Window, Some("0x2"));
        assert!(!r.active());
    }

    #[test]
    fn unknown_window_stop_ends_every_window_share() {
        let mut r = Raw::default();
        r.apply(true, CastKind::Window, Some("0x1"));
        r.apply(true, CastKind::Window, None);
        r.apply(false, CastKind::Window, Some("0x9"));
        assert!(!r.active());
        assert!(r.detail().windows.is_empty());
    }

    #[test]
    fn window_without_address_counts() {
        let mut r = Raw::default();
        r.apply(true, CastKind::Window, None);
        assert_eq!(r.shared(), (vec![], true));
        assert!(r.detail().windows.is_empty());
    }

    // Sequences as Hyprland 0.57 sends them.

    #[test]
    fn still_screen_stop_is_stale_while_the_stream_runs() {
        let mut r = Raw::default();
        r.set_streams(Some(1));
        r.apply(true, CastKind::Window, Some("0x1"));
        // No frame for 500 ms (nothing moved): Hyprland says "stopped".
        r.apply(false, CastKind::Window, Some("0x1"));
        assert!(r.active());
        assert_eq!(r.detail().windows, vec!["0x1".to_string()]);
        // Something moved: "started" again.
        r.apply(true, CastKind::Window, Some("0x1"));
        assert_eq!(r.detail().windows, vec!["0x1".to_string()]);
        // The real end after a still stretch sends nothing: the stream goes.
        r.apply(false, CastKind::Window, Some("0x1"));
        r.set_streams(Some(0));
        assert!(!r.active());
    }

    #[test]
    fn changed_target_replaces_the_old_one() {
        let mut r = Raw::default();
        r.set_streams(Some(1));
        r.apply(true, CastKind::Monitor, Some("DP-1"));
        r.apply(false, CastKind::Monitor, Some("DP-1"));
        r.apply(true, CastKind::Workspace, Some("3"));
        // The count taken after the stop.
        r.set_streams(Some(1));
        let d = r.detail();
        assert!(d.full.is_empty(), "old target left: {d:?}");
        assert_eq!(d.workspaces, vec!["3".to_string()]);
    }

    #[test]
    fn changed_target_with_two_streams_for_a_moment() {
        let mut r = Raw::default();
        r.set_streams(Some(1));
        r.apply(true, CastKind::Monitor, Some("DP-1"));
        r.set_streams(Some(2));
        r.apply(true, CastKind::Monitor, Some("DP-2"));
        r.apply(false, CastKind::Monitor, Some("DP-1"));
        assert_eq!(
            r.detail().full,
            vec!["DP-1".to_string(), "DP-2".to_string()]
        );
        r.set_streams(Some(1));
        assert_eq!(r.detail().full, vec!["DP-2".to_string()]);
    }

    #[test]
    fn stream_gone_first_then_stop() {
        let mut r = Raw::default();
        r.set_streams(Some(1));
        r.apply(true, CastKind::Region, Some("DP-1"));
        r.set_streams(Some(0));
        assert!(r.active(), "a live share stays until its stop");
        r.apply(false, CastKind::Region, Some("DP-1"));
        r.set_streams(Some(0));
        assert!(!r.active());
    }

    #[test]
    fn without_a_count_a_stop_ends_at_once() {
        let mut r = Raw::default();
        r.apply(true, CastKind::Monitor, Some("DP-1"));
        r.apply(false, CastKind::Monitor, Some("DP-1"));
        assert!(!r.active());
        // A count arriving later doesn't bring the target back; the stream
        // alone is a share without a known target.
        r.set_streams(Some(1));
        assert!(r.detail().full.is_empty());
        assert!(r.active());
    }

    /// Window A shared, the app switches to window B (xdph closes A's stream
    /// and opens B's), B stays still, so Hyprland sends nothing for B until
    /// it moves.
    #[test]
    fn switch_to_a_still_window_keeps_sharing() {
        let mut r = Raw::default();
        r.set_streams(Some(1));
        r.apply(true, CastKind::Window, Some("0xa"));
        // A's session ends (a real stop), its stream goes, B's comes.
        r.apply(false, CastKind::Window, Some("0xa"));
        r.set_streams(Some(0));
        r.set_streams(Some(1));
        assert!(r.active(), "B's stream runs");
        // B moves: its first frame, its start.
        r.apply(true, CastKind::Window, Some("0xb"));
        assert_eq!(r.detail().windows, vec!["0xb".to_string()]);
        // Still again: Hyprland's idle stop; moved to another workspace:
        // frames again. The share never ends meanwhile.
        r.apply(false, CastKind::Window, Some("0xb"));
        assert!(r.active());
        r.apply(true, CastKind::Window, Some("0xb"));
        assert_eq!(r.detail().windows, vec!["0xb".to_string()]);
        r.apply(false, CastKind::Window, Some("0xb"));
        r.set_streams(Some(0));
        assert!(!r.active());
    }

    #[test]
    fn switch_with_the_stream_kept_shows_the_old_target_until_the_new_one() {
        let mut r = Raw::default();
        r.set_streams(Some(1));
        r.apply(true, CastKind::Window, Some("0xa"));
        r.apply(false, CastKind::Window, Some("0xa"));
        assert_eq!(r.detail().windows, vec!["0xa".to_string()]);
        r.apply(true, CastKind::Monitor, Some("DP-1"));
        r.set_streams(Some(1));
        let d = r.detail();
        assert!(d.windows.is_empty());
        assert_eq!(d.full, vec!["DP-1".to_string()]);
    }

    /// From a real log: a count of 0 taken before the share, then
    /// start, Hyprland's idle stop (770 ms), start, idle stop. The stop waits
    /// for the next count; the share ends only when no xdph stream is left.
    #[test]
    fn real_log_idle_stop_waits_for_a_count() {
        let mut r = Raw::default();
        r.set_streams(Some(0));
        r.apply(true, CastKind::Window, Some("0x62c6ad219470"));
        r.apply(false, CastKind::Window, Some("0x62c6ad219470"));
        assert!(r.active(), "ended before the count");
        r.set_streams(Some(1));
        assert_eq!(r.detail().windows, vec!["0x62c6ad219470".to_string()]);
        r.apply(true, CastKind::Window, Some("0x62c6ad219470"));
        r.apply(false, CastKind::Window, Some("0x62c6ad219470"));
        r.set_streams(Some(1));
        assert!(r.active());
        // The app stops sharing while the window is still: no event, the
        // stream goes.
        r.set_streams(Some(0));
        assert!(!r.active());
    }

    #[test]
    fn stream_without_any_event_is_a_share() {
        let mut r = Raw::default();
        r.set_streams(Some(1));
        assert!(r.active());
        assert_eq!(r.shared(), (vec![], false));
        r.set_streams(Some(0));
        assert!(!r.active());
    }

    #[test]
    fn stale_ones_drop_oldest_first() {
        let mut r = Raw::default();
        r.set_streams(Some(2));
        r.apply(true, CastKind::Monitor, Some("DP-1"));
        r.apply(true, CastKind::Workspace, Some("3"));
        r.apply(false, CastKind::Monitor, Some("DP-1"));
        r.apply(false, CastKind::Workspace, Some("3"));
        assert!(r.active());
        r.set_streams(Some(1));
        let d = r.detail();
        assert!(d.full.is_empty());
        assert_eq!(d.workspaces, vec!["3".to_string()]);
    }
}
