//! A process plugin's messages within one run: the `hello` check and
//! `welcome`, then values, menus, notifications (rate limited), log lines
//! and health.

use std::collections::VecDeque;
use std::time::Duration;

use spectra_core::model::{Health, ModuleView};
use spectra_core::rt::time::Instant;

use super::proto::{self, In, Msg};
use super::runner::{End, ProcRunner};
use crate::command::line::Line;
use crate::health::Report;
use crate::ports::spawn::Proc;

/// At most this many notifications per plugin in `NOTIFY_WINDOW`.
pub const NOTIFY_MAX: usize = 3;
pub const NOTIFY_WINDOW: Duration = Duration::from_secs(60);

/// Every click a bar entry can send.
const ALL_ACTIONS: [&str; 5] = [
    "click",
    "right_click",
    "middle_click",
    "scroll_up",
    "scroll_down",
];

/// One run's view: what the bar entry shows.
#[derive(Default)]
pub(super) struct Session {
    pub(super) hello: bool,
    pub(super) actions: Vec<String>,
    pub(super) menu: bool,
    pub(super) last: Option<(Line, bool)>,
    pub(super) last_err: String,
}

impl ProcRunner {
    pub(super) fn show(&self, s: &Session) {
        let Some((l, private)) = s.last.clone() else {
            return;
        };
        self.report.send(Report::Value(ModuleView {
            text: l.text,
            alt: l.alt,
            icon: l.icon,
            tooltip: l.tooltip,
            state: l.state,
            class: l.class,
            percentage: l.percentage,
            private,
            actions: s.actions.clone(),
            menu: s.menu,
            rows: Vec::new(),
            data: l.data,
        }));
    }

    /// One message from the plugin; `Some` ends the run.
    pub(super) fn message(
        &self,
        s: &mut Session,
        p: &mut dyn Proc,
        text: &str,
        notes: &mut VecDeque<Instant>,
    ) -> Option<End> {
        let m = proto::parse(text);
        if !s.hello {
            let In::Hello {
                name,
                version,
                api,
                actions,
            } = m
            else {
                self.log.line(&format!("before hello, skipped: {text}"));
                return None;
            };
            let Some(api) = api else {
                return Some(End::Incompatible("its hello names no api".into()));
            };
            if let Some(why) = proto::incompatible(api) {
                p.send(&Msg::Stop.line());
                return Some(End::Incompatible(why));
            }
            let me = self.report.name();
            if name != me {
                self.log
                    .line(&format!("hello names {name:?}; running as {me:?}"));
            }
            self.log
                .line(&format!("hello: {name} {version}, api {}.{}", api.0, api.1));
            s.hello = true;
            s.actions = actions.unwrap_or_else(|| ALL_ACTIONS.map(String::from).to_vec());
            p.send(
                &Msg::Welcome {
                    settings: self.settings.clone(),
                    sharing: self.sharing,
                }
                .line(),
            );
            self.report.send(Report::health(Health::Running, ""));
            return None;
        }
        match m {
            In::Hello { .. } | In::Unknown(_) => {}
            In::State { line, private } => {
                s.last = Some((line, private));
                self.show(s);
            }
            In::Menu { rows, ids } => {
                if !s.menu {
                    s.menu = true;
                    self.show(s);
                }
                self.report.send(Report::Menu { rows, execs: ids });
            }
            In::Notify { summary, body } => {
                let now = Instant::now();
                while notes
                    .front()
                    .is_some_and(|t| now.duration_since(*t) >= NOTIFY_WINDOW)
                {
                    notes.pop_front();
                }
                if notes.len() < NOTIFY_MAX {
                    notes.push_back(now);
                    self.report.send(Report::Notify { summary, body });
                } else {
                    self.log.line(&format!(
                        "notification dropped (over {NOTIFY_MAX} a minute): {summary}"
                    ));
                }
            }
            In::Log(t) => self.log.line(&t),
            In::Commands(v) => self
                .report
                .send(Report::Commands(crate::commands::announced(
                    self.report.name(),
                    &v,
                ))),
            In::Health { ok, reason } => self.report.send(Report::Warning((!ok).then_some(reason))),
            In::Bad(why) => self.log.line(&format!("line skipped, {why}: {text}")),
        }
        None
    }
}
