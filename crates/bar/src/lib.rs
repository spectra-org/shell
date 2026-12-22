//! Bar module: validates `[bar]` and resolves one bar per monitor.

pub mod camera;
pub mod feature;
pub use feature::BarFeature;

pub mod resolve;

use std::collections::HashSet;
use std::future::Future;

use anyhow::{anyhow, bail};
use serde::Deserialize;
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{
    Bar, BarAudio, BarClock, BarCorners, BarInfo, BarNextcloud, BarPosition, BarPrivacy, BarStatus,
    BarTray, BarWorkspaces, Monitor, Roles,
};
use spectra_core::rt::sync::broadcast::error::RecvError;

#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    // Mirrors Bar field for field (but `custom`): Default, base() and Override::apply must change together.
    /// Show the bar (on every monitor unless a `[[bar.monitors]]` entry says otherwise).
    pub enable: bool,
    pub position: BarPosition,
    pub corners: BarCorners,
    /// What the bar shows, in order: `workspaces`, `spacer`, `tray`, `tray:<group name>`,
    /// `clock`, `audio`, `modes`, `weather`, `home`, `sharing`, `privacy`, `nextcloud`, `battery`, `connect`, `plugin:<name>` (a `[plugins.<name>]` or a `[[bar.custom]]`; `custom:<name>` names a `[[bar.custom]]` too), `status` (Wi-Fi, Bluetooth and battery in one
    /// pill), `wifi`, `bluetooth`; unknown ones are left out.
    pub entries: Vec<String>,
    /// `[bar.workspaces]`: the workspace indicator.
    pub workspaces: BarWorkspaces,
    /// `[bar.tray]`: the system tray, its groups and icon tint.
    pub tray: BarTray,
    /// `[bar.clock]`: the clock entry.
    pub clock: BarClock,
    /// `[bar.audio]`: the audio entry and its popout.
    pub audio: BarAudio,
    /// `[bar.privacy]`: the privacy entry (share, microphone, camera).
    pub privacy: BarPrivacy,
    /// `[bar.status]`: the status pill and the Wi-Fi and Bluetooth popouts.
    pub status: BarStatus,
    /// `[bar.nextcloud]`: the Nextcloud entry (folder sync, its popout).
    pub nextcloud: BarNextcloud,
    /// `[[bar.monitors]]`: per-monitor overrides; the first whose `match` fits a monitor applies.
    pub monitors: Vec<Override>,
    // Not part of `Bar`: the plugins feature runs them.
    /// `[[bar.custom]]`: small plugins defined here, a program each (like
    /// Waybar's `custom` modules), placed by a `plugin:<name>` or
    /// `custom:<name>` entry.
    pub custom: Vec<spectra_core::model::CustomModule>,
    /// The `[plugins.<name>]` names (the daemon's config loader sets them),
    /// placed by a `plugin:<name>` entry.
    #[serde(skip)]
    #[schemars(skip)]
    pub plugins: Vec<String>,
}

impl Default for Config {
    fn default() -> Self {
        let b = Bar::default();
        Self {
            enable: b.enable,
            position: b.position,
            corners: b.corners,
            entries: b.entries,
            workspaces: b.workspaces,
            tray: b.tray,
            clock: b.clock,
            audio: b.audio,
            privacy: b.privacy,
            status: b.status,
            nextcloud: b.nextcloud,
            monitors: Vec::new(),
            custom: Vec::new(),
            plugins: Vec::new(),
        }
    }
}

#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(deny_unknown_fields)]
pub struct Override {
    /// The monitor: a role (`main`, `comms`, `media`), a port name (`DP-3`) or
    /// `desc:<description prefix>`.
    #[serde(rename = "match")]
    pub matcher: String,
    /// Show the bar on this monitor (replaces `[bar] enable`).
    pub enable: Option<bool>,
    pub position: Option<BarPosition>,
    pub corners: Option<BarCorners>,
    /// This monitor's entries (replaces `[bar] entries` whole).
    pub entries: Option<Vec<String>>,
    /// This monitor's workspace indicator (replaces `[bar.workspaces]` whole).
    pub workspaces: Option<BarWorkspaces>,
    /// This monitor's tray (replaces `[bar.tray]` whole).
    pub tray: Option<BarTray>,
    /// This monitor's clock (replaces `[bar.clock]` whole).
    pub clock: Option<BarClock>,
    /// This monitor's audio entry (replaces `[bar.audio]` whole).
    pub audio: Option<BarAudio>,
    /// This monitor's privacy entry (replaces `[bar.privacy]` whole).
    pub privacy: Option<BarPrivacy>,
    /// This monitor's status pill (replaces `[bar.status]` whole).
    pub status: Option<BarStatus>,
    /// This monitor's Nextcloud entry (replaces `[bar.nextcloud]` whole).
    pub nextcloud: Option<BarNextcloud>,
}

impl Override {
    /// Base with every `Some` field replacing the base's.
    pub fn apply(&self, base: &Bar) -> Bar {
        Bar {
            enable: self.enable.unwrap_or(base.enable),
            position: self.position.unwrap_or(base.position),
            corners: self.corners.unwrap_or(base.corners),
            entries: self.entries.clone().unwrap_or_else(|| base.entries.clone()),
            workspaces: self
                .workspaces
                .clone()
                .unwrap_or_else(|| base.workspaces.clone()),
            tray: self.tray.clone().unwrap_or_else(|| base.tray.clone()),
            clock: self.clock.clone().unwrap_or_else(|| base.clock.clone()),
            audio: self.audio.clone().unwrap_or_else(|| base.audio.clone()),
            privacy: self.privacy.clone().unwrap_or_else(|| base.privacy.clone()),
            status: self.status.clone().unwrap_or_else(|| base.status.clone()),
            nextcloud: self
                .nextcloud
                .clone()
                .unwrap_or_else(|| base.nextcloud.clone()),
        }
    }
}

fn validate_bar(bar: &Bar, custom: &HashSet<&str>) -> anyhow::Result<()> {
    for i in &bar.status.icons {
        if !["wifi", "bluetooth", "battery"].contains(&i.as_str()) {
            bail!("status.icons: {i:?} is not wifi, bluetooth or battery");
        }
    }
    let w = &bar.workspaces;
    if !(1..=30).contains(&w.shown) {
        bail!("workspaces.shown must be 1-30, got {}", w.shown);
    }
    if w.per_monitor > 100 {
        bail!(
            "workspaces.per_monitor must be 0-100, got {}",
            w.per_monitor
        );
    }
    if w.max_windows > 30 {
        bail!("workspaces.max_windows must be 0-30, got {}", w.max_windows);
    }
    for (name, glyph) in &w.special.icons {
        if name.is_empty() {
            bail!("workspaces.special.icons names must not be empty");
        }
        if glyph.is_empty() {
            bail!("workspaces.special.icons.{name} must not be empty");
        }
    }
    let a = &bar.audio;
    if !(a.step > 0.0 && a.step <= 0.5) {
        bail!("audio.step must be > 0 and <= 0.5, got {}", a.step);
    }
    if !(a.max > 0.0 && a.max <= 2.0) {
        bail!("audio.max must be > 0 and <= 2.0, got {}", a.max);
    }
    if a.skip.iter().any(String::is_empty) {
        bail!("audio.skip names must not be empty");
    }
    if a.icons.keys().any(String::is_empty) {
        bail!("audio.icons names must not be empty");
    }
    if a.skip_inputs.iter().any(String::is_empty) {
        bail!("audio.skip_inputs names must not be empty");
    }
    let sections = &a.popout.sections;
    if sections.is_empty() {
        bail!("audio.popout.sections must not be empty (set enable = false)");
    }
    for (i, s) in sections.iter().enumerate() {
        if sections[..i].contains(s) {
            let name = format!("{s:?}").to_lowercase();
            bail!("audio.popout.sections lists \"{name}\" twice");
        }
    }
    if bar.clock.format.is_empty() {
        bail!("clock.format must not be empty");
    }
    if !(0.0..=1.0).contains(&bar.tray.tint_strength) {
        bail!(
            "tray.tint_strength must be 0.0-1.0, not {}",
            bar.tray.tint_strength
        );
    }
    let mut names = HashSet::new();
    let mut ids = HashSet::new();
    let mut cats = HashSet::new();
    for g in &bar.tray.groups {
        if let Some(n) = &g.name {
            if n.is_empty() {
                bail!("tray group name must not be empty");
            }
            if !names.insert(n.as_str()) {
                bail!("duplicate tray group name {n:?}");
            }
        }
        for id in &g.items {
            if !ids.insert(id.as_str()) {
                bail!("tray id {id:?} is in more than one group");
            }
        }
        for c in &g.categories {
            if c.is_empty() {
                bail!("tray category must not be empty");
            }
            if !cats.insert(c.as_str()) {
                bail!("tray category {c:?} is in more than one group");
            }
        }
    }
    for e in &bar.entries {
        if !known_entry(e, &names, custom) {
            bail!("unknown entry {e:?}");
        }
    }
    Ok(())
}

/// A built-in entry, `tray:<name>` for a named tray group, or
/// `custom:<name>` for a `[[bar.custom]]`, `plugin:<name>` for a `[plugins.<name>]`.
fn known_entry(e: &str, groups: &HashSet<&str>, custom: &HashSet<&str>) -> bool {
    match e {
        "workspaces" | "spacer" | "tray" | "clock" | "audio" | "modes" | "weather" | "home"
        | "sharing" | "privacy" | "nextcloud" | "battery" | "connect" | "status" | "wifi"
        | "bluetooth" => true,
        other => {
            other
                .strip_prefix("tray:")
                .is_some_and(|n| groups.contains(n))
                || ((other.starts_with("custom:") || other.starts_with("plugin:"))
                    && custom.contains(other))
        }
    }
}

/// Removes unknown entries from `entries`; one warning per removed entry.
fn drop_unknown(
    entries: &mut Vec<String>,
    tray: &BarTray,
    custom: &HashSet<&str>,
    at: &str,
) -> Vec<String> {
    let groups: HashSet<&str> = tray
        .groups
        .iter()
        .filter_map(|g| g.name.as_deref())
        .collect();
    let mut warnings = Vec::new();
    entries.retain(|e| {
        let ok = known_entry(e, &groups, custom);
        if !ok {
            warnings.push(format!("{at}: unknown entry {e:?} (left out)"));
        }
        ok
    });
    warnings
}

impl Config {
    /// The global bar.
    pub fn base(&self) -> Bar {
        Bar {
            enable: self.enable,
            position: self.position,
            corners: self.corners,
            entries: self.entries.clone(),
            workspaces: self.workspaces.clone(),
            tray: self.tray.clone(),
            clock: self.clock.clone(),
            audio: self.audio.clone(),
            privacy: self.privacy.clone(),
            status: self.status.clone(),
            nextcloud: self.nextcloud.clone(),
        }
    }

    /// The `custom:<name>` and `plugin:<name>` entries that name something
    /// (a `[[bar.custom]]` is a plugin too: both name it).
    fn custom_names(&self) -> HashSet<String> {
        let custom = self
            .custom
            .iter()
            .flat_map(|c| [format!("custom:{}", c.name), format!("plugin:{}", c.name)]);
        let plugins = self.plugins.iter().map(|n| format!("plugin:{n}"));
        custom.chain(plugins).collect()
    }

    /// Every entry some bar lists (`custom:<name>` places a module).
    pub fn placed(&self) -> HashSet<String> {
        let mut all: HashSet<String> = self.entries.iter().cloned().collect();
        for o in &self.monitors {
            all.extend(o.entries.iter().flatten().cloned());
        }
        all
    }

    /// Unknown entries (an app not in this build, a typo) are left out
    /// instead of failing the config; returns a warning for each.
    pub fn drop_unknown_entries(&mut self) -> Vec<String> {
        let names = self.custom_names();
        let custom: HashSet<&str> = names.iter().map(String::as_str).collect();
        let mut warnings = drop_unknown(&mut self.entries, &self.tray, &custom, "bar");
        for (i, o) in self.monitors.iter_mut().enumerate() {
            let tray = o.tray.clone().unwrap_or_else(|| self.tray.clone());
            if let Some(entries) = &mut o.entries {
                let at = format!("bar.monitors[{i}]");
                warnings.extend(drop_unknown(entries, &tray, &custom, &at));
            }
        }
        warnings
    }

    pub fn validate(&self) -> anyhow::Result<()> {
        spectra_core::model::validate_custom(&self.custom).map_err(|e| anyhow!("bar: {e}"))?;
        let names = self.custom_names();
        let custom: HashSet<&str> = names.iter().map(String::as_str).collect();
        let base = self.base();
        validate_bar(&base, &custom).map_err(|e| anyhow!("bar: {e}"))?;
        for (i, o) in self.monitors.iter().enumerate() {
            let at = format!("bar.monitors[{i}]");
            if o.matcher.is_empty() || o.matcher == "desc:" {
                bail!("{at}: match {:?} is not a valid monitor spec", o.matcher);
            }
            validate_bar(&o.apply(&base), &custom).map_err(|e| anyhow!("{at}: {e}"))?;
        }
        Ok(())
    }
}

fn compute(cfg: &Config, monitors: &[Monitor], roles: &Option<Roles>) -> BarInfo {
    match roles {
        Some(r) => resolve::bar_info(cfg, monitors, r),
        None => BarInfo {
            default: cfg.base(),
            monitors: Default::default(),
        },
    }
}

pub fn run(bus: Bus, cfg: Config) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut monitors: Vec<Monitor> = Vec::new();
        let mut roles: Option<Roles> = None;
        let mut last = compute(&cfg, &monitors, &roles);
        bus.publish(Event::slice(last.clone()));
        loop {
            match rx.recv().await {
                Ok(Event::WindowsChanged(s)) => monitors = s.monitors,
                Ok(Event::RolesChanged(r)) => roles = Some(r),
                Ok(_) => continue,
                Err(RecvError::Lagged(n)) => {
                    eprintln!("bar: bus lagged, skipped {n} events");
                    continue;
                }
                Err(RecvError::Closed) => return Ok(()),
            }
            let next = compute(&cfg, &monitors, &roles);
            if next != last {
                last = next.clone();
                bus.publish(Event::slice(next));
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::{
        AudioClick, AudioIcon, AudioLook, AudioPopoutOpen, AudioScroll, AudioSection, Snapshot,
        SpecialPlace, SpecialShow, SpecialWhen, TrayLook, TrayMenuIcons, TraySpreadBy, TraySubmenu,
        TrayTint, WorkspacesLook, WorkspacesOnly,
    };
    use std::sync::Arc;
    use std::time::Duration;

    fn cfg(t: &str) -> Config {
        toml::from_str(t).unwrap()
    }

    fn err(t: &str) -> String {
        format!("{:#}", cfg(t).validate().unwrap_err())
    }

    #[test]
    fn validate_rejects() {
        let cases: &[(&str, &str)] = &[
            ("entries = [\"clokc\"]", "bar: unknown entry \"clokc\""),
            (
                "entries = [\"tray:missing\"]",
                "bar: unknown entry \"tray:missing\"",
            ),
            (
                "[[tray.groups]]\nname = \"a\"\n[[tray.groups]]\nname = \"a\"",
                "bar: duplicate tray group name \"a\"",
            ),
            (
                "[[tray.groups]]\nname = \"a\"\nitems = [\"x\"]\n[[tray.groups]]\nname = \"b\"\nitems = [\"x\"]",
                "bar: tray id \"x\"",
            ),
            (
                "[[tray.groups]]\ncategories = [\"Network\"]\n[[tray.groups]]\ncategories = [\"Network\"]",
                "bar: tray category \"Network\"",
            ),
            (
                "[[tray.groups]]\ncategories = [\"\"]",
                "bar: tray category must not be empty",
            ),
            ("workspaces = { shown = 0 }", "bar: workspaces.shown"),
            ("workspaces = { shown = 31 }", "bar: workspaces.shown"),
            (
                "workspaces = { per_monitor = 101 }",
                "bar: workspaces.per_monitor",
            ),
            ("audio = { step = 0.0 }", "bar: audio.step"),
            ("audio = { step = 0.6 }", "bar: audio.step"),
            ("audio = { max = 2.5 }", "bar: audio.max"),
            ("clock = { format = \"\" }", "bar: clock.format"),
            ("[[monitors]]\nmatch = \"desc:\"", "bar.monitors[0]: match"),
            ("[[monitors]]\nmatch = \"\"", "bar.monitors[0]: match"),
            (
                "[[monitors]]\nmatch = \"DP-1\"\nentries = [\"nope\"]",
                "bar.monitors[0]: unknown entry \"nope\"",
            ),
        ];
        for (t, want) in cases {
            let e = err(t);
            assert!(e.starts_with(want), "{t:?} -> {e:?}, want prefix {want:?}");
        }
    }

    #[test]
    fn error_display_has_prefix_without_alternate() {
        let e = cfg("entries = [\"clokc\"]").validate().unwrap_err();
        assert_eq!(e.to_string(), "bar: unknown entry \"clokc\"");
        let e = cfg("[[monitors]]\nmatch = \"DP-1\"\nentries = [\"nope\"]")
            .validate()
            .unwrap_err();
        assert_eq!(e.to_string(), "bar.monitors[0]: unknown entry \"nope\"");
    }

    #[test]
    fn custom_entries_need_their_module() {
        let mut c = cfg("entries = [\"custom:vpn\", \"custom:mail\", \"clock\"]\n\
             [[custom]]\nname = \"vpn\"\nexec = \"vpn-ctl status\"\n\
             [[monitors]]\nmatch = \"DP-1\"\nentries = [\"custom:vpn\"]\n");
        assert_eq!(
            c.drop_unknown_entries(),
            ["bar: unknown entry \"custom:mail\" (left out)"]
        );
        c.validate().unwrap();
        assert!(c.placed().contains("custom:vpn"));
        let mut both =
            cfg("entries = [\"plugin:vpn\"]\n[[custom]]\nname = \"vpn\"\nexec = \"x\"\n");
        assert!(
            both.drop_unknown_entries().is_empty(),
            "plugin: names a [[bar.custom]]"
        );
        let mut p = cfg("entries = [\"plugin:vpnd\", \"plugin:nope\", \"custom:vpnd\"]\n");
        p.plugins = vec!["vpnd".into()];
        assert_eq!(
            p.drop_unknown_entries(),
            [
                "bar: unknown entry \"plugin:nope\" (left out)",
                "bar: unknown entry \"custom:vpnd\" (left out)"
            ]
        );
        assert!(p.placed().contains("plugin:vpnd"));
        let e =
            cfg("[[custom]]\nname = \"a\"\nexec = \"x\"\n[[custom]]\nname = \"a\"\nexec = \"y\"")
                .validate()
                .unwrap_err();
        assert!(e.to_string().contains("twice"), "{e}");
    }

    #[test]
    fn plugin_entries_need_their_plugin() {
        let mut c = cfg("entries = [\"plugin:ws\", \"plugin:gone\", \"clock\"]\n");
        c.plugins = vec!["ws".into()];
        assert_eq!(
            c.drop_unknown_entries(),
            ["bar: unknown entry \"plugin:gone\" (left out)"]
        );
        c.validate().unwrap();
        assert!(c.placed().contains("plugin:ws"));
    }

    #[test]
    fn unknown_entries_are_dropped_with_warnings() {
        let mut c = cfg(concat!(
            "entries = [\"clock\", \"homee\", \"tray:a\", \"tray:x\"]\n",
            "[[tray.groups]]\nname = \"a\"\n",
            "[[monitors]]\nmatch = \"DP-1\"\nentries = [\"nope\", \"audio\"]\n",
            "[[monitors]]\nmatch = \"DP-2\"\n",
        ));
        let w = c.drop_unknown_entries();
        assert_eq!(
            w,
            [
                "bar: unknown entry \"homee\" (left out)",
                "bar: unknown entry \"tray:x\" (left out)",
                "bar.monitors[0]: unknown entry \"nope\" (left out)",
            ]
        );
        assert_eq!(c.entries, ["clock", "tray:a"]);
        assert_eq!(c.monitors[0].entries, Some(vec!["audio".to_string()]));
        assert_eq!(c.monitors[1].entries, None);
        c.validate().unwrap();
        assert!(cfg("").drop_unknown_entries().is_empty());
    }

    #[test]
    fn validate_accepts_weather_entry() {
        cfg("entries = [\"weather\"]").validate().unwrap();
        cfg("[[monitors]]\nmatch = \"DP-1\"\nentries = [\"weather\", \"clock\"]")
            .validate()
            .unwrap();
        assert!(!cfg("").entries.contains(&"weather".to_string()));
    }

    #[test]
    fn status_entries_and_icons() {
        let mut c = cfg(
            "entries = [\"status\", \"wifi\", \"bluetooth\"]\nstatus = { icons = [\"battery\", \"wifi\"] }",
        );
        c.validate().unwrap();
        assert!(c.drop_unknown_entries().is_empty());
        assert_eq!(c.base().status.icons, ["battery", "wifi"]);
        assert_eq!(cfg("").status.icons, ["wifi", "bluetooth", "battery"]);
        assert!(!cfg("").entries.contains(&"status".to_string()));
        assert!(cfg("status = { icons = [\"vpn\"] }").validate().is_err());
    }

    #[test]
    fn battery_entry_is_known_but_not_default() {
        let mut c = cfg("entries = [\"battery\", \"clock\"]");
        c.validate().unwrap();
        assert!(c.drop_unknown_entries().is_empty());
        assert_eq!(c.entries, ["battery", "clock"]);
        assert!(!cfg("").entries.contains(&"battery".to_string()));
    }

    #[test]
    fn validate_accepts_sharing_entry() {
        cfg("entries = [\"sharing\", \"clock\"]")
            .validate()
            .unwrap();
        cfg("[[monitors]]\nmatch = \"DP-1\"\nentries = [\"clock\", \"sharing\"]")
            .validate()
            .unwrap();
        // Not a default: without it the chip takes the modes glyph's place.
        assert!(!cfg("").entries.contains(&"sharing".to_string()));
        let mut c = cfg("entries = [\"sharing\", \"clock\"]");
        assert!(c.drop_unknown_entries().is_empty());
    }

    #[test]
    fn validate_accepts_home_entry() {
        cfg("entries = [\"home\", \"clock\"]").validate().unwrap();
        assert!(!cfg("").entries.contains(&"home".to_string()));
    }

    #[test]
    fn validate_accepts_connect_entry() {
        cfg("entries = [\"clock\", \"connect\"]")
            .validate()
            .unwrap();
        assert!(!cfg("").entries.contains(&"connect".to_string()));
    }

    #[test]
    fn validate_accepts_named_group_entry() {
        cfg("entries = [\"tray:chat\", \"tray\"]\n[[tray.groups]]\nname = \"chat\"\nitems = [\"discord\"]")
            .validate()
            .unwrap();
        cfg("").validate().unwrap();
    }

    #[test]
    fn tray_look_and_submenu_default() {
        for t in ["", "[tray]\nrest_collapsed = true"] {
            let c = cfg(t);
            assert_eq!(c.tray.look, TrayLook::Pills, "{t:?}");
            assert_eq!(c.tray.submenu, TraySubmenu::Title, "{t:?}");
        }
    }

    #[test]
    fn tray_look_and_submenu_parse() {
        let c = cfg("[tray]\nlook = \"divider\"\nsubmenu = \"inline\"");
        assert_eq!(c.tray.look, TrayLook::Divider);
        assert_eq!(c.tray.submenu, TraySubmenu::Inline);
        c.validate().unwrap();
        let c = cfg("[tray]\nlook = \"pills\"\nsubmenu = \"title\"");
        assert_eq!(c.tray.look, TrayLook::Pills);
        assert_eq!(c.tray.submenu, TraySubmenu::Title);
    }

    #[test]
    fn tray_look_and_submenu_reject_unknown() {
        for t in [
            "[tray]\nlook = \"blob\"",
            "[tray]\nlook = \"Pills\"",
            "[tray]\nsubmenu = \"popup\"",
            "[[monitors]]\nmatch = \"DP-1\"\ntray = { look = \"blob\" }",
            "[[monitors]]\nmatch = \"DP-1\"\ntray = { submenu = \"Inline\" }",
        ] {
            assert!(toml::from_str::<Config>(t).is_err(), "{t:?} parsed");
        }
    }

    #[test]
    fn privacy_entry_and_show() {
        use spectra_core::model::PrivacyShow;
        let c = cfg(
            "entries = [\"privacy\"]\nprivacy = { show = \"always\" }\n[[monitors]]\nmatch = \"DP-1\"\nprivacy = {}\n[[monitors]]\nmatch = \"DP-2\"\nenable = true",
        );
        c.validate().unwrap();
        let base = c.base();
        assert_eq!(base.entries, ["privacy"]);
        assert_eq!(base.privacy.show, PrivacyShow::Always);
        assert_eq!(c.monitors[0].apply(&base).privacy.show, PrivacyShow::Used);
        assert_eq!(c.monitors[1].apply(&base).privacy.show, PrivacyShow::Always);
        assert!(toml::from_str::<Config>("privacy = { show = \"never\" }").is_err());
    }

    #[test]
    fn nextcloud_entry_and_show() {
        use spectra_core::model::NextcloudShow;
        let c = cfg(
            "entries = [\"nextcloud\"]\nnextcloud = { show = \"always\" }\n[[monitors]]\nmatch = \"DP-1\"\nnextcloud = {}\n[[monitors]]\nmatch = \"DP-2\"\nenable = true",
        );
        c.validate().unwrap();
        let base = c.base();
        assert_eq!(base.entries, ["nextcloud"]);
        assert_eq!(base.nextcloud.show, NextcloudShow::Always);
        assert_eq!(
            c.monitors[0].apply(&base).nextcloud.show,
            NextcloudShow::Active
        );
        assert_eq!(
            c.monitors[1].apply(&base).nextcloud.show,
            NextcloudShow::Always
        );
        assert_eq!(Config::default().nextcloud.show, NextcloudShow::Active);
        assert!(toml::from_str::<Config>("nextcloud = { show = \"idle\" }").is_err());
    }

    #[test]
    fn tray_look_override_replaces_whole() {
        let c = cfg(
            "[tray]\nlook = \"divider\"\nsubmenu = \"inline\"\n[[monitors]]\nmatch = \"DP-1\"\ntray = { submenu = \"inline\" }\n[[monitors]]\nmatch = \"DP-2\"\nentries = [\"tray\"]",
        );
        c.validate().unwrap();
        let base = c.base();
        assert_eq!(base.tray.look, TrayLook::Divider);
        assert_eq!(base.tray.submenu, TraySubmenu::Inline);
        // An override's tray replaces the global one whole: missing keys take built-in defaults.
        let o = c.monitors[0].apply(&base);
        assert_eq!(o.tray.look, TrayLook::Pills);
        assert_eq!(o.tray.submenu, TraySubmenu::Inline);
        // No tray in the override: the global one carries through.
        let o = c.monitors[1].apply(&base);
        assert_eq!(o.tray.look, TrayLook::Divider);
        assert_eq!(o.tray.submenu, TraySubmenu::Inline);
    }

    #[test]
    fn tray_menu_icons_and_recolour_default() {
        for t in [
            "",
            "[tray]\nlook = \"divider\"",
            "[[monitors]]\nmatch = \"DP-1\"\ntray = {}",
        ] {
            let c = cfg(t);
            assert_eq!(c.tray.menu_icons, TrayMenuIcons::Glyphs, "{t:?}");
            assert!(c.tray.recolour, "{t:?}");
            let base = c.base();
            for m in &c.monitors {
                let o = m.apply(&base);
                assert_eq!(o.tray.menu_icons, TrayMenuIcons::Glyphs, "{t:?}");
                assert!(o.tray.recolour, "{t:?}");
            }
        }
    }

    #[test]
    fn tray_menu_icons_and_recolour_parse() {
        for (v, want) in [
            ("glyphs", TrayMenuIcons::Glyphs),
            ("tint", TrayMenuIcons::Tint),
            ("app", TrayMenuIcons::App),
        ] {
            let c = cfg(&format!("[tray]\nmenu_icons = \"{v}\"\nrecolour = false"));
            c.validate().unwrap();
            assert_eq!(c.tray.menu_icons, want);
            assert!(!c.tray.recolour);
        }
        // A per-monitor tray replaces the global one whole.
        let c = cfg(
            "[tray]\nmenu_icons = \"app\"\nrecolour = false\n[[monitors]]\nmatch = \"DP-1\"\ntray = { menu_icons = \"tint\" }",
        );
        let o = c.monitors[0].apply(&c.base());
        assert_eq!(o.tray.menu_icons, TrayMenuIcons::Tint);
        assert!(o.tray.recolour);
    }

    #[test]
    fn tray_menu_icons_and_recolour_reject_bad() {
        for t in [
            "[tray]\nmenu_icons = \"glyph\"",
            "[tray]\nmenu_icons = \"Glyphs\"",
            "[tray]\nmenu_icons = true",
            "[tray]\nrecolour = \"yes\"",
            "[tray]\nrecolor = true",
            "[[monitors]]\nmatch = \"DP-1\"\ntray = { menu_icons = \"none\" }",
        ] {
            assert!(toml::from_str::<Config>(t).is_err(), "{t:?} parsed");
        }
    }

    #[test]
    fn tray_spread_by_default_parse_and_reject() {
        assert_eq!(cfg("").tray.spread_by, TraySpreadBy::Hue);
        for (v, want) in [("hue", TraySpreadBy::Hue), ("app", TraySpreadBy::App)] {
            let c = cfg(&format!("[tray]\ntint = \"spread\"\nspread_by = \"{v}\""));
            c.validate().unwrap();
            assert_eq!(c.tray.spread_by, want);
        }
        for t in [
            "[tray]\nspread_by = \"Hue\"",
            "[tray]\nspread_by = \"position\"",
        ] {
            assert!(toml::from_str::<Config>(t).is_err(), "{t:?} parsed");
        }
    }

    #[test]
    fn tray_tint_default_parse_and_reject() {
        for t in [
            "",
            "[tray]\nmenu_icons = \"tint\"",
            "[[monitors]]\nmatch = \"DP-1\"\ntray = {}",
        ] {
            let c = cfg(t);
            assert_eq!(c.tray.tint, TrayTint::Spread, "{t:?}");
            for m in &c.monitors {
                assert_eq!(m.apply(&c.base()).tray.tint, TrayTint::Spread, "{t:?}");
            }
        }
        for (v, want) in [
            ("accent", TrayTint::Accent),
            ("shade", TrayTint::Shade),
            ("none", TrayTint::None),
            ("primary", TrayTint::Primary),
            ("spread", TrayTint::Spread),
        ] {
            let c = cfg(&format!("[tray]\ntint = \"{v}\""));
            c.validate().unwrap();
            assert_eq!(c.tray.tint, want);
        }
        // A per-monitor tray replaces the global one whole.
        let c = cfg(
            "[tray]\ntint = \"shade\"\n[[monitors]]\nmatch = \"DP-1\"\ntray = { recolour = false }",
        );
        assert_eq!(c.monitors[0].apply(&c.base()).tray.tint, TrayTint::Spread);
        for t in [
            "[tray]\ntint = \"Shade\"",
            "[tray]\ntint = \"silhouette\"",
            "[tray]\ntint = \"palette\"",
            "[tray]\ntint = \"None\"",
            "[tray]\ntint = \"Accent\"",
            "[tray]\ntint = \"Primary\"",
            "[tray]\ntint = \"Spread\"",
            "[tray]\ntint = true",
            "[[monitors]]\nmatch = \"DP-1\"\ntray = { tint = \"off\" }",
        ] {
            assert!(toml::from_str::<Config>(t).is_err(), "{t:?} parsed");
        }
        // A config still using the removed "flat" gets a clear error.
        let e = toml::from_str::<Config>("[tray]\ntint = \"flat\"")
            .unwrap_err()
            .to_string();
        assert!(
            e.contains("flat")
                && e.contains("accent")
                && e.contains("shade")
                && e.contains("spread"),
            "{e}"
        );
        // The removed "palette" names its replacement.
        let e = toml::from_str::<Config>("[tray]\ntint = \"palette\"")
            .unwrap_err()
            .to_string();
        assert!(e.contains("was removed") && e.contains("spread"), "{e}");
    }

    #[test]
    fn tray_move_menu_off_by_default() {
        assert!(!cfg("").tray.move_menu);
        assert!(cfg("[tray]\nmove_menu = true").tray.move_menu);
        assert!(toml::from_str::<Config>("[tray]\nmove_menu = \"yes\"").is_err());
    }

    #[test]
    fn tray_tint_strength() {
        assert_eq!(cfg("").tray.tint_strength, 0.6);
        for v in ["0.0", "0.5", "1.0", "0", "1"] {
            let c = cfg(&format!("[tray]\ntint_strength = {v}"));
            c.validate().unwrap();
            assert_eq!(c.tray.tint_strength, v.parse::<f64>().unwrap());
        }
        for v in ["-0.1", "1.01", "2"] {
            let e = err(&format!("[tray]\ntint_strength = {v}"));
            assert!(e.starts_with("bar: tray.tint_strength"), "{e}");
        }
        let e = err("[[monitors]]\nmatch = \"DP-1\"\ntray = { tint_strength = 1.5 }");
        assert!(e.contains("tint_strength"), "{e}");
        assert!(toml::from_str::<Config>("[tray]\ntint_strength = \"high\"").is_err());
        // A per-monitor tray replaces the global one whole.
        let c = cfg("[tray]\ntint_strength = 0.5\n[[monitors]]\nmatch = \"DP-1\"\ntray = {}");
        assert_eq!(c.monitors[0].apply(&c.base()).tray.tint_strength, 0.6);
    }

    #[test]
    fn workspaces_look_default_and_parse() {
        assert_eq!(cfg("").workspaces.look, WorkspacesLook::Dots);
        assert_eq!(
            cfg("[workspaces]\nshown = 3").workspaces.look,
            WorkspacesLook::Dots
        );
        for (v, want) in [
            ("dots", WorkspacesLook::Dots),
            ("numbers", WorkspacesLook::Numbers),
            ("numbers-merged", WorkspacesLook::NumbersMerged),
            ("dots-merged", WorkspacesLook::DotsMerged),
        ] {
            let c = cfg(&format!("[workspaces]\nlook = \"{v}\""));
            assert_eq!(c.workspaces.look, want, "{v}");
            c.validate().unwrap();
        }
    }

    #[test]
    fn workspaces_look_rejects_unknown() {
        for t in [
            "[workspaces]\nlook = \"pills\"",
            "[workspaces]\nlook = \"Dots\"",
            "[workspaces]\nlook = \"numbers_merged\"",
            "[[monitors]]\nmatch = \"DP-1\"\nworkspaces = { look = \"blob\" }",
        ] {
            assert!(toml::from_str::<Config>(t).is_err(), "{t:?} parsed");
        }
    }

    #[test]
    fn workspaces_look_per_monitor() {
        let c = cfg(
            "[workspaces]\nlook = \"numbers\"\n[[monitors]]\nmatch = \"DP-1\"\nworkspaces = { look = \"dots-merged\" }\n[[monitors]]\nmatch = \"DP-2\"\nentries = [\"workspaces\"]",
        );
        c.validate().unwrap();
        let base = c.base();
        assert_eq!(base.workspaces.look, WorkspacesLook::Numbers);
        // An override's workspaces replaces the global one whole.
        assert_eq!(
            c.monitors[0].apply(&base).workspaces.look,
            WorkspacesLook::DotsMerged
        );
        assert_eq!(
            c.monitors[1].apply(&base).workspaces.look,
            WorkspacesLook::Numbers
        );
    }

    #[test]
    fn workspaces_only_active_default_and_parse() {
        let w = cfg("").workspaces;
        assert_eq!(w.only, WorkspacesOnly::All);
        assert!(w.windows && w.focused);
        assert_eq!(w.max_windows, 0);
        let c = cfg(
            "[workspaces]\nonly = \"active\"\nwindows = false\nfocused = false\nmax_windows = 5",
        );
        c.validate().unwrap();
        let w = &c.workspaces;
        assert_eq!(w.only, WorkspacesOnly::Active);
        assert!(!w.windows && !w.focused);
        assert_eq!(w.max_windows, 5);
        let c = cfg(
            "[[monitors]]\nmatch = \"DP-1\"\nworkspaces = { only = \"active\", max_windows = 3 }",
        );
        let m = c.monitors[0].apply(&c.base()).workspaces;
        assert_eq!(m.only, WorkspacesOnly::Active);
        assert_eq!(m.max_windows, 3);
    }

    #[test]
    fn workspaces_only_active_rejects() {
        for t in [
            "[workspaces]\nonly = \"current\"",
            "[workspaces]\nonly = \"Active\"",
            "[workspaces]\nwindows = \"symbols\"",
            "[workspaces]\nfocused = \"fill\"",
            "[workspaces]\nmax_windows = -1",
        ] {
            assert!(toml::from_str::<Config>(t).is_err(), "{t:?} parsed");
        }
        let e = err("[workspaces]\nmax_windows = 31");
        assert!(e.starts_with("bar: workspaces.max_windows"), "{e}");
    }

    #[test]
    fn workspaces_special_default() {
        for t in [
            "",
            "[workspaces]\nlook = \"numbers\"",
            "[workspaces.special]\nname = false",
        ] {
            let s = cfg(t).workspaces.special;
            assert_eq!(s.place, SpecialPlace::Pill, "{t:?}");
            assert_eq!(s.show, SpecialShow::All, "{t:?}");
            assert!(!s.name, "{t:?}");
            assert!(!s.windows, "{t:?}");
            assert!(s.icons.is_empty(), "{t:?}");
        }
    }

    #[test]
    fn workspaces_special_parse() {
        for (v, want) in [
            ("pill", SpecialPlace::Pill),
            ("inline", SpecialPlace::Inline),
            ("swap", SpecialPlace::Swap),
        ] {
            let c = cfg(&format!("[workspaces.special]\nplace = \"{v}\""));
            assert_eq!(c.workspaces.special.place, want, "{v}");
            c.validate().unwrap();
        }
        let c = cfg(
            "[workspaces.special]\nshow = \"open\"\nname = true\nwindows = true\nicons = { magic = \"auto_awesome\", chat = \"forum\" }",
        );
        c.validate().unwrap();
        let s = &c.workspaces.special;
        assert_eq!(s.show, SpecialShow::Open);
        assert!(s.name && s.windows);
        assert_eq!(s.icons["magic"], "auto_awesome");
        assert_eq!(s.icons["chat"], "forum");
        assert_eq!(
            cfg("[workspaces.special]\nshow = \"all\"")
                .workspaces
                .special
                .show,
            SpecialShow::All
        );
    }

    #[test]
    fn workspaces_special_rejects() {
        for t in [
            "[workspaces.special]\nplace = \"bottom\"",
            "[workspaces.special]\nplace = \"Pill\"",
            "[workspaces.special]\nshow = \"none\"",
            "[workspaces.special]\nname = \"yes\"",
            "[workspaces.special]\nwindows = 1",
            "[workspaces.special]\nicons = [\"star\"]",
            "[workspaces.special]\nglyph = \"star\"",
            "[[monitors]]\nmatch = \"DP-1\"\nworkspaces = { special = { place = \"blob\" } }",
        ] {
            assert!(toml::from_str::<Config>(t).is_err(), "{t:?} parsed");
        }
        let e = err("[workspaces.special]\nicons = { \"\" = \"star\" }");
        assert!(e.starts_with("bar: workspaces.special.icons"), "{e}");
        let e = err("[workspaces.special]\nicons = { magic = \"\" }");
        assert!(e.starts_with("bar: workspaces.special.icons"), "{e}");
        let e = err(
            "[[monitors]]\nmatch = \"DP-1\"\nworkspaces = { special = { icons = { a = \"\" } } }",
        );
        assert!(
            e.starts_with("bar.monitors[0]: workspaces.special.icons"),
            "{e}"
        );
    }

    #[test]
    fn workspaces_special_per_monitor_replaces_whole() {
        let c = cfg(
            "[workspaces]\nlook = \"numbers\"\n[workspaces.special]\nplace = \"swap\"\nname = true\n\
             [[monitors]]\nmatch = \"DP-1\"\nworkspaces = { special = { windows = true } }\n\
             [[monitors]]\nmatch = \"DP-2\"\nclock = { format = \"hh\" }",
        );
        c.validate().unwrap();
        let base = c.base();
        assert_eq!(base.workspaces.special.place, SpecialPlace::Swap);
        assert!(base.workspaces.special.name);
        // An override's workspaces replaces the global one whole, special too.
        let one = c.monitors[0].apply(&base).workspaces;
        assert_eq!(one.look, WorkspacesLook::Dots);
        assert_eq!(one.special.place, SpecialPlace::Pill);
        assert!(!one.special.name);
        assert!(one.special.windows);
        assert_eq!(
            c.monitors[1].apply(&base).workspaces.special,
            base.workspaces.special
        );
    }

    #[test]
    fn workspaces_special_when() {
        assert_eq!(cfg("").workspaces.special.when, SpecialWhen::Open);
        assert_eq!(
            cfg("[workspaces.special]\nplace = \"swap\"")
                .workspaces
                .special
                .when,
            SpecialWhen::Open
        );
        for (v, want) in [("open", SpecialWhen::Open), ("always", SpecialWhen::Always)] {
            let c = cfg(&format!("[workspaces.special]\nwhen = \"{v}\""));
            assert_eq!(c.workspaces.special.when, want, "{v}");
            c.validate().unwrap();
        }
        for t in [
            "[workspaces.special]\nwhen = \"never\"",
            "[workspaces.special]\nwhen = \"Always\"",
            "[workspaces.special]\nwhen = true",
            "[[monitors]]\nmatch = \"DP-1\"\nworkspaces = { special = { when = \"closed\" } }",
        ] {
            assert!(toml::from_str::<Config>(t).is_err(), "{t:?} parsed");
        }
        let c = cfg("[workspaces.special]\nwhen = \"always\"\n\
             [[monitors]]\nmatch = \"DP-1\"\nworkspaces = { special = { place = \"inline\" } }\n\
             [[monitors]]\nmatch = \"DP-2\"\nworkspaces = { special = { when = \"always\" } }");
        let base = c.base();
        assert_eq!(base.workspaces.special.when, SpecialWhen::Always);
        // A per-monitor workspaces replaces the global one whole: back to open.
        assert_eq!(
            c.monitors[0].apply(&base).workspaces.special.when,
            SpecialWhen::Open
        );
        assert_eq!(
            c.monitors[1].apply(&base).workspaces.special.when,
            SpecialWhen::Always
        );
    }

    #[test]
    fn audio_look_icons_skip_default() {
        for t in ["", "[audio]\nstep = 0.1"] {
            let c = cfg(t);
            assert_eq!(c.audio.look, AudioLook::Ring, "{t:?}");
            assert!(c.audio.icons.is_empty(), "{t:?}");
            assert!(c.audio.skip.is_empty(), "{t:?}");
        }
    }

    #[test]
    fn audio_look_parse() {
        for (v, want) in [
            ("output", AudioLook::Output),
            ("ring", AudioLook::Ring),
            ("outputs", AudioLook::Outputs),
            ("bar", AudioLook::Bar),
            ("volume", AudioLook::Volume),
        ] {
            let c = cfg(&format!("[audio]\nlook = \"{v}\""));
            assert_eq!(c.audio.look, want, "{v}");
            c.validate().unwrap();
        }
    }

    #[test]
    fn audio_icons_and_skip_parse() {
        let c = cfg(
            "[audio]\nskip = [\"alsa_output.hdmi\"]\n[audio.icons]\n\"alsa_output.a\" = \"headphones\"\n\"alsa_output.b\" = \"speaker\"\n\"alsa_output.c\" = \"tv\"",
        );
        c.validate().unwrap();
        assert_eq!(c.audio.skip, vec!["alsa_output.hdmi"]);
        assert_eq!(c.audio.icons["alsa_output.a"], AudioIcon::Headphones);
        assert_eq!(c.audio.icons["alsa_output.b"], AudioIcon::Speaker);
        assert_eq!(c.audio.icons["alsa_output.c"], AudioIcon::Tv);
    }

    #[test]
    fn audio_look_and_icons_reject_unknown() {
        for t in [
            "[audio]\nlook = \"ring2\"",
            "[audio]\nlook = \"Output\"",
            "[audio.icons]\n\"a\" = \"headset\"",
            "[audio.icons]\n\"a\" = \"TV\"",
            "[audio]\nskip = \"a\"",
            "[[monitors]]\nmatch = \"DP-1\"\naudio = { look = \"blob\" }",
            "[[monitors]]\nmatch = \"DP-1\"\naudio = { icons = { a = \"car\" } }",
        ] {
            assert!(toml::from_str::<Config>(t).is_err(), "{t:?} parsed");
        }
    }

    #[test]
    fn audio_empty_names_rejected() {
        assert!(err("[audio]\nskip = [\"\"]").starts_with("bar: audio.skip"));
        assert!(err("[audio.icons]\n\"\" = \"tv\"").starts_with("bar: audio.icons"));
        assert!(
            err("[[monitors]]\nmatch = \"DP-1\"\naudio = { skip = [\"\"] }")
                .starts_with("bar.monitors[0]: audio.skip")
        );
    }

    #[test]
    fn audio_override_replaces_whole() {
        let c = cfg(
            "[audio]\nlook = \"ring\"\nskip = [\"x\"]\nstep = 0.1\n[[monitors]]\nmatch = \"DP-1\"\naudio = { look = \"outputs\" }\n[[monitors]]\nmatch = \"DP-2\"\nentries = [\"audio\"]",
        );
        c.validate().unwrap();
        let base = c.base();
        assert_eq!(base.audio.look, AudioLook::Ring);
        // An override's audio replaces the global one whole: missing keys take built-in defaults.
        let o = c.monitors[0].apply(&base);
        assert_eq!(o.audio.look, AudioLook::Outputs);
        assert!(o.audio.skip.is_empty());
        assert_eq!(o.audio.step, 0.05);
        let o = c.monitors[1].apply(&base);
        assert_eq!(o.audio, base.audio);
    }

    #[test]
    fn audio_clicks_popout_default() {
        let a = cfg("").audio;
        assert_eq!(a.click, AudioClick::NextOutput);
        assert_eq!(a.middle_click, AudioClick::Mute);
        assert_eq!(a.right_click, AudioClick::Popout);
        assert_eq!(a.scroll, AudioScroll::Volume);
        assert!(a.skip_inputs.is_empty());
        assert!(a.popout.enable);
        assert_eq!(a.popout.open, AudioPopoutOpen::Hover);
        assert_eq!(
            a.popout.sections,
            vec![
                AudioSection::Outputs,
                AudioSection::Volume,
                AudioSection::Inputs,
                AudioSection::Mic
            ]
        );
        // A popout table with only some keys keeps the other defaults.
        let p = cfg("[audio.popout]\nopen = \"click\"").audio.popout;
        assert!(p.enable);
        assert_eq!(p.sections.len(), 4);
    }

    #[test]
    fn audio_clicks_popout_parse() {
        let c = cfg(
            "[audio]\nclick = \"popout\"\nmiddle_click = \"none\"\nright_click = \"next-output\"\nscroll = \"output\"\nskip_inputs = [\"alsa_input.webcam\"]\n[audio.popout]\nenable = false\nopen = \"click\"\nsections = [\"mic\", \"outputs\"]",
        );
        c.validate().unwrap();
        let a = &c.audio;
        assert_eq!(a.click, AudioClick::Popout);
        assert_eq!(a.middle_click, AudioClick::None);
        assert_eq!(a.right_click, AudioClick::NextOutput);
        assert_eq!(a.scroll, AudioScroll::Output);
        assert_eq!(a.skip_inputs, vec!["alsa_input.webcam"]);
        assert!(!a.popout.enable);
        assert_eq!(a.popout.open, AudioPopoutOpen::Click);
        assert_eq!(
            a.popout.sections,
            vec![AudioSection::Mic, AudioSection::Outputs]
        );
        for (v, want) in [("mute", AudioClick::Mute), ("none", AudioClick::None)] {
            assert_eq!(cfg(&format!("[audio]\nclick = \"{v}\"")).audio.click, want);
        }
        assert_eq!(
            cfg("[audio]\nscroll = \"none\"").audio.scroll,
            AudioScroll::None
        );
    }

    #[test]
    fn audio_clicks_popout_reject_unknown() {
        for t in [
            "[audio]\nclick = \"next_output\"",
            "[audio]\nmiddle_click = \"Mute\"",
            "[audio]\nright_click = \"menu\"",
            "[audio]\nscroll = \"volume-up\"",
            "[audio.popout]\nopen = \"always\"",
            "[audio.popout]\nsections = [\"streams\"]",
            "[audio.popout]\nsize = 3",
            "[[monitors]]\nmatch = \"DP-1\"\naudio = { click = \"blob\" }",
            "[[monitors]]\nmatch = \"DP-1\"\naudio = { popout = { sections = [\"x\"] } }",
        ] {
            assert!(toml::from_str::<Config>(t).is_err(), "{t:?} parsed");
        }
    }

    #[test]
    fn audio_popout_sections_validated() {
        assert!(err("[audio.popout]\nsections = []").starts_with("bar: audio.popout.sections"));
        assert!(
            err("[audio.popout]\nsections = [\"mic\", \"mic\"]")
                .starts_with("bar: audio.popout.sections")
        );
        assert!(err("[audio]\nskip_inputs = [\"\"]").starts_with("bar: audio.skip_inputs"));
        assert!(
            err("[[monitors]]\nmatch = \"DP-1\"\naudio = { popout = { sections = [] } }")
                .starts_with("bar.monitors[0]: audio.popout.sections")
        );
    }

    #[test]
    fn audio_popout_override_replaces_whole() {
        let c = cfg(
            "[audio]\nright_click = \"none\"\n[audio.popout]\nopen = \"click\"\n[[monitors]]\nmatch = \"DP-1\"\naudio = { scroll = \"none\" }",
        );
        c.validate().unwrap();
        let o = c.monitors[0].apply(&c.base());
        assert_eq!(o.audio.scroll, AudioScroll::None);
        assert_eq!(o.audio.right_click, AudioClick::Popout);
        assert_eq!(o.audio.popout.open, AudioPopoutOpen::Hover);
    }

    fn snap() -> Snapshot {
        Snapshot {
            monitors: vec![Monitor {
                name: "DP-1".into(),
                x: 0,
                width: 1,
                height: 1,
                active_ws: 1,
                special_ws: None,
                description: "d".into(),
                ..Default::default()
            }],
            windows: vec![],
        }
    }

    async fn drain(
        rx: &mut spectra_core::rt::sync::broadcast::Receiver<Event>,
    ) -> Vec<Arc<BarInfo>> {
        let mut out = Vec::new();
        while let Ok(Ok(ev)) =
            spectra_core::rt::time::timeout(Duration::from_millis(100), rx.recv()).await
        {
            if let Some(i) = ev.part::<BarInfo>() {
                out.push(Arc::new(i.clone()));
            }
        }
        out
    }

    #[spectra_core::rt::test]
    async fn run_publishes_default_then_per_monitor() {
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let task = spectra_core::rt::spawn(run(bus.clone(), Config::default()));
        let got = drain(&mut rx).await;
        assert_eq!(got.len(), 1);
        assert!(got[0].monitors.is_empty());

        bus.publish(Event::WindowsChanged(snap()));
        assert!(drain(&mut rx).await.is_empty());

        bus.publish(Event::RolesChanged(Roles::default()));
        let got = drain(&mut rx).await;
        assert_eq!(got.len(), 1);
        assert!(got[0].monitors.contains_key("DP-1"));

        bus.publish(Event::WindowsChanged(snap()));
        bus.publish(Event::RolesChanged(Roles::default()));
        assert!(drain(&mut rx).await.is_empty());
        task.abort();
    }
}
