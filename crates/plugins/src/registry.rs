//! The registry: every plugin of every tier, its health and (tier 1) its
//! value; `state.plugins` is its view. Runners report, the loop applies.

use std::collections::{BTreeMap, HashMap, HashSet};

use spectra_core::model::{
    CommandAction, Health, ModuleView, PluginAsk, PluginCommand, PluginStatus, PluginsInfo,
};

use crate::health::Report;

/// What the loop must do after a report.
#[derive(Clone, Debug, PartialEq)]
pub enum Effect {
    /// The plugin stopped for good: the one notice (184 PE2).
    Stopped {
        name: String,
        reason: String,
        log: String,
    },
    /// A process plugin asked for a notification.
    Notify {
        name: String,
        summary: String,
        body: String,
    },
}

#[derive(Default)]
pub struct Registry {
    list: Vec<PluginStatus>,
    values: BTreeMap<String, ModuleView>,
    execs: HashMap<String, Vec<String>>,
    /// Stopped and told; cleared when it starts again.
    told: HashSet<String>,
    /// Its look failed: its program's reports wait for a restart.
    held: HashSet<String>,
    /// `[[commands]]` by plugin, and what its running program announced.
    fixed: HashMap<String, Vec<PluginCommand>>,
    announced: HashMap<String, Vec<PluginCommand>>,
    ask: Option<PluginAsk>,
}

impl Registry {
    /// A plugin, in config order. A second one of the same name replaces it.
    pub fn add(&mut self, s: PluginStatus) {
        match self.list.iter_mut().find(|p| p.name == s.name) {
            Some(p) => *p = s,
            None => self.list.push(s),
        }
    }

    /// Holds a plugin whose look failed: only failures apply until `release`.
    pub fn hold(&mut self, name: &str) {
        self.held.insert(name.to_string());
        self.values.remove(name);
    }

    pub fn release(&mut self, name: &str) {
        self.held.remove(name);
    }

    pub fn get(&self, name: &str) -> Option<&PluginStatus> {
        self.list.iter().find(|p| p.name == name)
    }

    /// The command of the menu row `row` from its last run.
    pub fn exec(&self, name: &str, row: usize) -> Option<String> {
        self.execs
            .get(name)?
            .get(row)
            .filter(|e| !e.trim().is_empty())
            .cloned()
    }

    /// Applies a report; `now`: unix seconds. Unknown names are ignored.
    pub fn apply(&mut self, name: &str, r: Report, now: u64) -> Option<Effect> {
        let p = self.list.iter_mut().find(|p| p.name == name)?;
        if self.held.contains(name)
            && !matches!(&r, Report::Health { health, .. } if health.failed())
        {
            return None;
        }
        match r {
            Report::Health {
                health,
                reason,
                tries,
                retry_s,
                tail,
            } => {
                if p.health != health {
                    p.since = Some(now);
                }
                if health != Health::Running {
                    self.announced.remove(name);
                }
                // A warning stays while it keeps running.
                if !(health == Health::Running && p.health == Health::Running) {
                    p.reason = reason;
                }
                p.health = health;
                if p.reason.is_empty() && matches!(health, Health::Running | Health::Starting) {
                    p.reason = settings_warning(p);
                }
                p.tries = tries;
                p.retry_s = retry_s;
                if health != Health::Running {
                    p.tail = tail;
                }
                match health {
                    Health::Running | Health::Starting => {
                        self.told.remove(name);
                    }
                    h if h.failed() && self.told.insert(name.to_string()) => {
                        return Some(Effect::Stopped {
                            name: name.to_string(),
                            reason: p.reason.clone(),
                            log: p.log.clone(),
                        });
                    }
                    _ => {}
                }
            }
            Report::Commands(c) => {
                self.announced.insert(name.to_string(), c);
            }
            Report::Warning(w) => p.reason = w.unwrap_or_else(|| settings_warning(p)),
            Report::Value(mut v) => {
                if let Some(old) = self.values.get(name) {
                    v.rows = old.rows.clone();
                }
                self.values.insert(name.to_string(), v);
            }
            Report::Menu { rows, execs } => {
                if let Some(v) = self.values.get_mut(name) {
                    v.rows = rows;
                }
                self.execs.insert(name.to_string(), execs);
            }
            Report::Notify { summary, body } => {
                return Some(Effect::Notify {
                    name: name.to_string(),
                    summary,
                    body,
                });
            }
        }
        None
    }

    /// `state.plugins`: a module shows only while it runs with a value.
    pub fn info(&self) -> PluginsInfo {
        let running = |n: &str| self.get(n).is_some_and(|p| p.health == Health::Running);
        PluginsInfo {
            list: self.list.clone(),
            modules: self
                .values
                .iter()
                .filter(|(n, _)| running(n))
                .map(|(n, v)| (n.clone(), v.clone()))
                .collect(),
            failing: self.list.iter().any(|p| p.health.failed()),
            commands: self
                .list
                .iter()
                .filter(|p| p.health == Health::Running)
                .flat_map(|p| {
                    let fixed = self.fixed.get(&p.name).into_iter().flatten();
                    fixed.chain(self.announced.get(&p.name).into_iter().flatten())
                })
                .cloned()
                .collect(),
            ask: self.ask.clone(),
            ..Default::default()
        }
    }

    /// A plugin's `[[commands]]` (set when it is registered).
    pub fn set_commands(&mut self, name: &str, c: Vec<PluginCommand>) {
        self.fixed.insert(name.to_string(), c);
        self.announced.remove(name);
    }

    /// A running plugin's command by id, fixed or announced.
    pub fn command(&self, name: &str, id: &str) -> Option<&PluginCommand> {
        let running = self.get(name).is_some_and(|p| p.health == Health::Running);
        let all = self
            .fixed
            .get(name)
            .into_iter()
            .chain(self.announced.get(name));
        all.flatten().find(|c| c.id == id).filter(|_| running)
    }

    /// Asks the shell to carry out a command (a window, popout, pick list).
    pub fn ask(&mut self, plugin: &str, command: &str, action: CommandAction) {
        let seq = self.ask.as_ref().map_or(1, |a| a.seq + 1);
        self.ask = Some(PluginAsk {
            seq,
            plugin: plugin.to_string(),
            command: command.to_string(),
            action,
        });
    }
}

/// The warning a running plugin with refused settings keeps.
fn settings_warning(p: &PluginStatus) -> String {
    let bad: Vec<&str> = p
        .settings
        .iter()
        .filter(|r| !r.error.is_empty())
        .map(|r| r.key.as_str())
        .collect();
    match bad.as_slice() {
        [] => String::new(),
        [k] => format!("settings: {k} is refused, its default is used"),
        ks => format!(
            "settings: {} are refused, their defaults are used",
            ks.join(", ")
        ),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::MenuRow;

    #[test]
    fn lists_the_commands_of_running_plugins() {
        let mut r = Registry::default();
        r.add(PluginStatus {
            name: "vpn".into(),
            ..Default::default()
        });
        let cmd = |id: &str| PluginCommand {
            plugin: "vpn".into(),
            id: id.into(),
            name: id.into(),
            ..Default::default()
        };
        r.set_commands("vpn", vec![cmd("off")]);
        r.apply("vpn", Report::Commands(vec![cmd("connect-home")]), 1);
        assert!(r.info().commands.is_empty(), "not running yet");
        r.apply("vpn", Report::health(Health::Running, ""), 2);
        r.apply("vpn", Report::Commands(vec![cmd("connect-home")]), 3);
        let ids: Vec<_> = r.info().commands.iter().map(|c| c.id.clone()).collect();
        assert_eq!(ids, ["off", "connect-home"]);
        assert!(r.command("vpn", "connect-home").is_some());
        r.apply("vpn", Report::health(Health::BackingOff, "exit 1"), 4);
        assert!(r.info().commands.is_empty() && r.command("vpn", "off").is_none());
        r.ask("vpn", "off", CommandAction::Window);
        r.ask("vpn", "off", CommandAction::Window);
        assert_eq!(r.info().ask.unwrap().seq, 2);
    }

    #[test]
    fn a_refused_setting_is_a_warning_while_it_runs() {
        let mut r = Registry::default();
        r.add(PluginStatus {
            name: "vpn".into(),
            settings: vec![spectra_core::model::SettingRow {
                key: "wait".into(),
                error: "above 10".into(),
                ..Default::default()
            }],
            ..Default::default()
        });
        r.apply("vpn", Report::health(Health::Running, ""), 1);
        assert_eq!(
            r.get("vpn").unwrap().reason,
            "settings: wait is refused, its default is used"
        );
        r.apply(
            "vpn",
            Report::Warning(Some("a line was not JSON".into())),
            2,
        );
        r.apply("vpn", Report::Warning(None), 3);
        assert_eq!(
            r.get("vpn").unwrap().reason,
            "settings: wait is refused, its default is used"
        );
    }

    fn reg() -> Registry {
        let mut r = Registry::default();
        r.add(PluginStatus {
            name: "vpn".into(),
            log: "/l/vpn.log".into(),
            ..Default::default()
        });
        r
    }

    fn health(h: Health, why: &str) -> Report {
        Report::health(h, why)
    }

    #[test]
    fn a_module_shows_only_while_running() {
        let mut r = reg();
        r.apply(
            "vpn",
            Report::Value(ModuleView {
                text: "home".into(),
                ..Default::default()
            }),
            1,
        );
        assert!(r.info().modules.is_empty(), "starting: not yet");
        r.apply("vpn", health(Health::Running, ""), 2);
        assert_eq!(r.info().modules["vpn"].text, "home");
        assert_eq!(r.get("vpn").unwrap().since, Some(2));
        r.apply("vpn", health(Health::BackingOff, "exit 1"), 3);
        assert!(r.info().modules.is_empty(), "PE2: hidden while it fails");
        assert!(!r.info().failing);
    }

    #[test]
    fn a_stop_is_told_once_until_it_runs_again() {
        let mut r = reg();
        let e = r.apply("vpn", health(Health::Stopped, "exit 127"), 1);
        assert_eq!(
            e,
            Some(Effect::Stopped {
                name: "vpn".into(),
                reason: "exit 127".into(),
                log: "/l/vpn.log".into()
            })
        );
        assert!(r.info().failing);
        assert_eq!(r.apply("vpn", health(Health::Stopped, "again"), 2), None);
        r.apply("vpn", health(Health::Starting, ""), 3);
        assert!(r.apply("vpn", health(Health::Stopped, "x"), 4).is_some());
        assert_eq!(r.apply("nope", health(Health::Stopped, "x"), 4), None);
    }

    #[test]
    fn warnings_stay_while_running_and_menus_keep_their_rows() {
        let mut r = reg();
        r.apply("vpn", health(Health::Running, ""), 1);
        r.apply(
            "vpn",
            Report::Warning(Some("a line was not JSON".into())),
            2,
        );
        r.apply("vpn", health(Health::Running, ""), 3);
        assert_eq!(r.get("vpn").unwrap().reason, "a line was not JSON");
        r.apply("vpn", Report::Value(ModuleView::default()), 4);
        let rows = vec![MenuRow {
            label: "home".into(),
            ..Default::default()
        }];
        r.apply(
            "vpn",
            Report::Menu {
                rows: rows.clone(),
                execs: vec!["up home".into()],
            },
            5,
        );
        r.apply(
            "vpn",
            Report::Value(ModuleView {
                text: "x".into(),
                ..Default::default()
            }),
            6,
        );
        assert_eq!(r.info().modules["vpn"].rows, rows);
        assert_eq!(r.exec("vpn", 0).as_deref(), Some("up home"));
        assert_eq!(r.exec("vpn", 1), None);
    }
}
