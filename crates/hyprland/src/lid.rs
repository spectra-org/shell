//! The laptop lid (166 part 6): what closing and opening it does, as a
//! pure plan of Hyprland requests. Closed with an external screen: the
//! panel's workspaces move to it and the panel goes off; closed alone:
//! lock (logind suspends after, per its HandleLidSwitch). Opened: the
//! panel comes back.

use serde::Deserialize;

/// `[lid]`: what the shell does when the laptop lid closes. logind does
/// the rest (suspend), per `HandleLidSwitch*` (the NixOS preset sets them).
#[derive(Deserialize, Debug, Clone, PartialEq, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct LidConfig {
    /// Closed with another screen on: `"panel_off"` moves the panel's
    /// workspaces to that screen and turns the panel off; `"nothing"`.
    pub docked: Docked,
    /// Closed with no other screen: `"lock"` locks before logind suspends
    /// (no frame of the desktop shows on wake); `"nothing"`.
    pub alone: Alone,
}

impl Default for LidConfig {
    fn default() -> Self {
        LidConfig {
            docked: Docked::PanelOff,
            alone: Alone::Lock,
        }
    }
}

#[derive(Deserialize, Debug, Clone, Copy, PartialEq, Eq, schemars::JsonSchema)]
#[serde(rename_all = "snake_case")]
pub enum Docked {
    PanelOff,
    Nothing,
}

#[derive(Deserialize, Debug, Clone, Copy, PartialEq, Eq, schemars::JsonSchema)]
#[serde(rename_all = "snake_case")]
pub enum Alone {
    Lock,
    Nothing,
}

/// One thing to do: a request on Hyprland's socket, or locking (the bus's
/// `LockRequest`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Step {
    Request(String),
    Lock,
}

/// What the plan remembers between events.
#[derive(Debug, Default)]
pub struct Lid {
    pub closed: bool,
    /// The panel this turned off (to turn back on).
    pub panel_off: Option<String>,
}

/// A laptop panel (`eDP`, `LVDS`, `DSI`).
pub fn is_panel(name: &str) -> bool {
    ["eDP", "LVDS", "DSI"].iter().any(|p| name.starts_with(p))
}

/// Hyprland's stand-in when no screen is left.
fn real(name: &str) -> bool {
    !name.starts_with("FALLBACK") && !name.starts_with("HEADLESS")
}

#[derive(Deserialize)]
struct Mon {
    name: String,
    #[serde(default)]
    focused: bool,
}

#[derive(Deserialize)]
struct Ws {
    id: i64,
    monitor: String,
}

/// A Lua string literal.
fn lua(s: &str) -> String {
    format!("\"{}\"", s.replace('\\', "\\\\").replace('"', "\\\""))
}

fn panel_on(name: &str, on: bool) -> Step {
    Step::Request(format!(
        "eval hl.monitor({{ output = {}, disabled = {} }})",
        lua(name),
        !on
    ))
}

/// The lid closed; `monitors` and `workspaces` are `j/monitors` and
/// `j/workspaces` right now.
pub fn closed(
    cfg: &LidConfig,
    lid: &mut Lid,
    monitors: &str,
    workspaces: &str,
) -> anyhow::Result<Vec<Step>> {
    lid.closed = true;
    let mons: Vec<Mon> = serde_json::from_str(monitors)?;
    let panel = mons.iter().find(|m| is_panel(&m.name));
    let others: Vec<&Mon> = mons
        .iter()
        .filter(|m| !is_panel(&m.name) && real(&m.name))
        .collect();
    let Some(panel) = panel else {
        return Ok(Vec::new());
    };
    if others.is_empty() {
        return Ok(match cfg.alone {
            Alone::Lock => vec![Step::Lock],
            Alone::Nothing => Vec::new(),
        });
    }
    if cfg.docked == Docked::Nothing {
        return Ok(Vec::new());
    }
    let to = others.iter().find(|m| m.focused).unwrap_or(&others[0]);
    let wss: Vec<Ws> = serde_json::from_str(workspaces)?;
    let mut steps: Vec<Step> = wss
        .iter()
        .filter(|w| w.monitor == panel.name && w.id > 0)
        .map(|w| {
            Step::Request(format!(
                "dispatch hl.dsp.workspace.move({{ workspace = \"{}\", monitor = {} }})",
                w.id,
                lua(&to.name)
            ))
        })
        .collect();
    steps.push(panel_on(&panel.name, false));
    lid.panel_off = Some(panel.name.clone());
    Ok(steps)
}

/// The lid opened: the panel this turned off comes back.
pub fn opened(lid: &mut Lid) -> Vec<Step> {
    lid.closed = false;
    lid.panel_off
        .take()
        .map(|p| vec![panel_on(&p, true)])
        .unwrap_or_default()
}

/// The screens changed (`names`: Hyprland's monitors). The last external
/// unplugged with the lid shut is closing it alone: the panel back on (or
/// Hyprland has no screen) and lock.
pub fn monitors(cfg: &LidConfig, lid: &mut Lid, names: &[String]) -> Vec<Step> {
    if !lid.closed || lid.panel_off.is_none() || names.iter().any(|n| real(n)) {
        return Vec::new();
    }
    let mut steps = opened(lid);
    lid.closed = true;
    if cfg.alone == Alone::Lock {
        steps.push(Step::Lock);
    }
    steps
}

#[cfg(test)]
mod tests {
    use super::*;

    const DOCKED: &str = r#"[{"name":"eDP-1","focused":true},{"name":"DP-1","focused":false}]"#;
    const ALONE: &str = r#"[{"name":"eDP-1","focused":true}]"#;
    const WS: &str = r#"[{"id":1,"monitor":"DP-1"},{"id":5,"monitor":"eDP-1"},{"id":-98,"monitor":"eDP-1"},{"id":6,"monitor":"eDP-1"}]"#;

    fn req(s: &str) -> Step {
        Step::Request(s.into())
    }

    #[test]
    fn docked_moves_the_panels_workspaces_and_turns_it_off_then_on() {
        let cfg = LidConfig::default();
        let mut lid = Lid::default();
        let steps = closed(&cfg, &mut lid, DOCKED, WS).unwrap();
        assert_eq!(
            steps,
            [
                req(r#"dispatch hl.dsp.workspace.move({ workspace = "5", monitor = "DP-1" })"#),
                req(r#"dispatch hl.dsp.workspace.move({ workspace = "6", monitor = "DP-1" })"#),
                req(r#"eval hl.monitor({ output = "eDP-1", disabled = true })"#),
            ]
        );
        assert_eq!(
            opened(&mut lid),
            [req(
                r#"eval hl.monitor({ output = "eDP-1", disabled = false })"#
            )]
        );
        assert_eq!(opened(&mut lid), []);
    }

    #[test]
    fn alone_locks_and_nothing_does_nothing() {
        let mut lid = Lid::default();
        assert_eq!(
            closed(&LidConfig::default(), &mut lid, ALONE, "[]").unwrap(),
            [Step::Lock]
        );
        assert_eq!(opened(&mut lid), []);
        let off = LidConfig {
            docked: Docked::Nothing,
            alone: Alone::Nothing,
        };
        assert_eq!(closed(&off, &mut lid, ALONE, "[]").unwrap(), []);
        assert_eq!(closed(&off, &mut lid, DOCKED, WS).unwrap(), []);
        // No panel (a desktop): nothing.
        assert_eq!(
            closed(
                &LidConfig::default(),
                &mut lid,
                r#"[{"name":"DP-1"}]"#,
                "[]"
            )
            .unwrap(),
            []
        );
    }

    #[test]
    fn unplugging_the_last_screen_with_the_lid_shut_locks() {
        let cfg = LidConfig::default();
        let mut lid = Lid::default();
        closed(&cfg, &mut lid, DOCKED, WS).unwrap();
        assert_eq!(monitors(&cfg, &mut lid, &["DP-1".into()]), []);
        assert_eq!(
            monitors(&cfg, &mut lid, &["FALLBACK".into()]),
            [
                req(r#"eval hl.monitor({ output = "eDP-1", disabled = false })"#),
                Step::Lock
            ]
        );
        assert!(lid.closed);
        assert_eq!(monitors(&cfg, &mut lid, &[]), []);
    }

    #[test]
    fn names_are_quoted_for_lua() {
        assert_eq!(lua(r#"a"b\c"#), r#""a\"b\\c""#);
    }
}
