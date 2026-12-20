//! How Hyprland numbers workspaces, for the window rescue: hyprsplit's
//! ranges asked from hyprsplit's own Lua (so its monitor priority list
//! counts), else split-monitor-workspaces' count over the monitors in id
//! order, else one row. And the requests that move windows by address.

use std::collections::BTreeMap;

use serde::Deserialize;
use spectra_core::displays::WorkspaceScheme;
use spectra_core::model::WindowMove;

use crate::lid::{lua, move_workspace};

const MARK: &str = "spectra-ws:";

/// `eval` returns only ok or an error, so the answer comes as the error.
pub const HYPRSPLIT: &str = concat!(
    "eval local h = package.loaded[\"hyprsplit\"] ",
    "if type(h) ~= \"table\" then h = rawget(_G, \"hs\") end ",
    "if type(h) ~= \"table\" or type(h.MonitorRange) ~= \"table\" then error(\"spectra-ws:none\", 0) end ",
    "local t = {} ",
    "for _, m in ipairs(hl.get_monitors()) do ",
    "if not m.is_mirror and m.id ~= -1 then ",
    "local r = h.MonitorRange:new(m) ",
    "t[#t + 1] = m.name .. \"=\" .. r.min .. \"-\" .. r.max ",
    "end end ",
    "error(\"spectra-ws:\" .. table.concat(t, \",\"), 0)"
);

pub const SPLIT_COUNT: &str = "j/getoption plugin:split-monitor-workspaces:count";

/// hyprsplit's answer to `HYPRSPLIT`; `None` without hyprsplit.
pub fn hyprsplit(reply: &str) -> Option<BTreeMap<String, (i64, i64)>> {
    let list = reply[reply.find(MARK)? + MARK.len()..].trim();
    if list == "none" {
        return None;
    }
    let mut ranges = BTreeMap::new();
    for item in list.split(',').filter(|s| !s.is_empty()) {
        let (name, range) = item.split_once('=')?;
        let (a, b) = range.split_once('-')?;
        ranges.insert(name.to_string(), (a.parse().ok()?, b.parse().ok()?));
    }
    Some(ranges)
}

#[derive(Deserialize)]
struct Count {
    int: i64,
}

#[derive(Deserialize)]
struct Mon {
    id: i64,
    name: String,
    #[serde(default)]
    disabled: bool,
}

/// split-monitor-workspaces: `count` per monitor, by monitor id.
pub fn split_monitor(
    count_reply: &str,
    monitors_json: &str,
) -> Option<BTreeMap<String, (i64, i64)>> {
    let n = serde_json::from_str::<Count>(count_reply).ok()?.int;
    let mut mons: Vec<Mon> = serde_json::from_str(monitors_json).ok()?;
    mons.retain(|m| !m.disabled && m.id >= 0);
    mons.sort_by_key(|m| m.id);
    (n > 0).then(|| {
        mons.into_iter()
            .enumerate()
            .map(|(i, m)| (m.name, (i as i64 * n + 1, (i as i64 + 1) * n)))
            .collect()
    })
}

pub fn pick(hyprsplit_reply: Option<&str>, split: Option<(&str, &str)>) -> WorkspaceScheme {
    hyprsplit_reply
        .and_then(hyprsplit)
        .or_else(|| split.and_then(|(c, m)| split_monitor(c, m)))
        .map_or(WorkspaceScheme::Global, WorkspaceScheme::PerOutput)
}

/// Each window to its workspace (quietly), then each of those workspaces
/// onto its monitor: a new workspace is made wherever the window was.
pub fn window_moves(moves: &[WindowMove]) -> Vec<String> {
    let mut cmds: Vec<String> = moves
        .iter()
        .map(|m| {
            format!(
                "dispatch hl.dsp.window.move({{ workspace = \"{}\", window = {}, follow = false }})",
                m.workspace,
                lua(&format!("address:{}", m.address))
            )
        })
        .collect();
    let mut placed: Vec<(i64, &str)> = Vec::new();
    for m in moves {
        if !placed.contains(&(m.workspace, m.monitor.as_str())) {
            placed.push((m.workspace, &m.monitor));
            cmds.push(move_workspace(m.workspace, &m.monitor));
        }
    }
    cmds
}

#[cfg(test)]
#[path = "scheme_tests.rs"]
mod tests;
