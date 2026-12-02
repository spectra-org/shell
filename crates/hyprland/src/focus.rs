//! Focusing a notification's app window: which window (pure, from
//! `j/clients`), and the Lua dispatches that bring it. Titles are never
//! read (009).

use anyhow::{Context, Result};
use serde::Deserialize;
use spectra_core::model::{FocusHow, FocusRequest};

/// How far up the sender's parents an ancestor match looks.
const ANCESTORS: usize = 8;

#[derive(Deserialize, Clone, Debug, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct Client {
    pub address: String,
    pub pid: i64,
    #[serde(default)]
    pub class: String,
    #[serde(default)]
    pub initial_class: String,
    #[serde(default)]
    pub mapped: bool,
    #[serde(default)]
    pub workspace: Ws,
    /// 0 = focused now, higher = longer ago; -1 = never.
    #[serde(default = "never", rename = "focusHistoryID")]
    pub focus_history_id: i64,
}

#[derive(Deserialize, Clone, Debug, Default, PartialEq)]
pub struct Ws {
    #[serde(default)]
    pub id: Option<i64>,
    #[serde(default)]
    pub name: String,
}

fn never() -> i64 {
    -1
}

pub fn clients(json: &str) -> Result<Vec<Client>> {
    serde_json::from_str(json).context("parsing j/clients")
}

pub fn active_workspace(json: &str) -> Result<Ws> {
    serde_json::from_str(json).context("parsing j/activeworkspace")
}

fn norm(s: &str) -> String {
    s.trim().trim_end_matches(".desktop").to_lowercase()
}

/// The window to focus: the sender's own (by pid), else one whose class or
/// initial class is one of `classes`, else one owned by an ancestor of the
/// sender (`ancestors`, nearest first). Among several, the most recently
/// focused.
pub fn pick<'a>(
    clients: &'a [Client],
    pid: Option<u32>,
    classes: &[String],
    ancestors: &[u32],
) -> Option<&'a Client> {
    let mapped: Vec<&Client> = clients.iter().filter(|c| c.mapped).collect();
    let recent = |list: Vec<&'a Client>| {
        list.into_iter()
            .min_by_key(|c| (c.focus_history_id < 0, c.focus_history_id))
    };
    if let Some(p) = pid
        && let Some(c) = recent(
            mapped
                .iter()
                .copied()
                .filter(|c| c.pid == i64::from(p))
                .collect(),
        )
    {
        return Some(c);
    }
    let wanted: Vec<String> = classes
        .iter()
        .map(|c| norm(c))
        .filter(|c| !c.is_empty())
        .collect();
    let by_class = mapped
        .iter()
        .copied()
        .filter(|c| wanted.contains(&norm(&c.class)) || wanted.contains(&norm(&c.initial_class)))
        .collect();
    if let Some(c) = recent(by_class) {
        return Some(c);
    }
    ancestors.iter().find_map(|a| {
        recent(
            mapped
                .iter()
                .copied()
                .filter(|c| c.pid == i64::from(*a))
                .collect(),
        )
    })
}

fn lua(s: &str) -> String {
    s.replace('\\', "\\\\").replace('"', "\\\"")
}

/// The dispatch commands for `how`: `bring` moves the window to the active
/// workspace first (not from or to a special workspace).
pub fn commands(c: &Client, how: FocusHow, active: Option<&Ws>) -> Vec<String> {
    let win = format!("window = \"address:{}\"", lua(&c.address));
    let mut out = Vec::new();
    if how == FocusHow::None {
        return out;
    }
    if how == FocusHow::Bring
        && let Some(a) = active
        && let (Some(to), Some(from)) = (a.id, c.workspace.id)
        && to > 0
        && from > 0
        && to != from
    {
        out.push(format!(
            "dispatch hl.dsp.window.move({{ workspace = \"{to}\", follow = false, {win} }})"
        ));
    }
    out.push(format!("dispatch hl.dsp.focus({{ {win} }})"));
    out
}

/// The parent pids of `pid`, nearest first, from /proc (stops at 1).
pub fn ancestors(pid: u32) -> Vec<u32> {
    let mut out = Vec::new();
    let mut cur = pid;
    while out.len() < ANCESTORS {
        let Some(pp) = std::fs::read_to_string(format!("/proc/{cur}/stat"))
            .ok()
            .and_then(|s| parent_of(&s))
        else {
            break;
        };
        if pp <= 1 {
            break;
        }
        out.push(pp);
        cur = pp;
    }
    out
}

/// The ppid field of a /proc/<pid>/stat line (after the `(comm)`, which
/// may hold spaces and parentheses).
fn parent_of(stat: &str) -> Option<u32> {
    let rest = &stat[stat.rfind(')')? + 1..];
    rest.split_whitespace().nth(1)?.parse().ok()
}

/// What to dispatch for `req`, given the replies of `j/clients` and
/// `j/activeworkspace`; empty when no window matches.
pub fn plan(req: &FocusRequest, clients_json: &str, active_json: &str) -> Result<Vec<String>> {
    let list = clients(clients_json)?;
    let anc = req.pid.map(ancestors).unwrap_or_default();
    let Some(c) = pick(&list, req.pid, &req.classes, &anc) else {
        return Ok(Vec::new());
    };
    let active = active_workspace(active_json).ok();
    Ok(commands(c, req.how, active.as_ref()))
}

#[cfg(test)]
mod tests;
