//! `[privacy.share]` (130) onto the sharing preset: an item left out of
//! `hide` takes its settings out of the preset's modes, `relaxed` window
//! shares fill the `share-window` mode, and the items are kept for the
//! per-share override.

use serde_json::Value;
use spectra_core::model::Mode;
use spectra_core::reactions::Registry;

use super::CMode;
use crate::model::{ShareItem, SharePrivacy, WindowShares};
use crate::presets;

/// The preset's mode a share's own changes go into (priority 200).
pub const OVERRIDE: &str = "share-override";
/// The preset's mode of a relaxed window-only share.
pub const WINDOW: &str = "share-window";
/// The preset's mode on from a share's first moment (the hold).
pub const HOLD: &str = "privacy";

/// One item as the card and `spectra privacy` show it.
#[derive(Clone, Debug)]
pub struct ItemDef {
    pub item: ShareItem,
    pub label: String,
    pub icon: String,
    pub hides: String,
    /// Each setting with the value that hides it (the preset's).
    pub values: Vec<(String, Value)>,
    /// In `[privacy.share] live`: one share may change it.
    pub live: bool,
    /// Hidden by config (the preset with the config's keys).
    pub config: bool,
}

pub struct Share {
    pub items: Vec<ItemDef>,
    pub cfg: SharePrivacy,
}

/// The preset's item table: (label, icon, hides, keys).
fn table(item: ShareItem) -> Option<(String, String, String, Vec<String>)> {
    let t = presets::items()?;
    let v = t.get(item.name())?;
    let s = |k: &str| v.get(k).and_then(|x| x.as_str()).unwrap_or("").to_string();
    let keys = v
        .get("keys")?
        .as_array()?
        .iter()
        .filter_map(|k| k.as_str().map(str::to_string))
        .collect();
    Some((s("label"), s("icon"), s("hides"), keys))
}

fn is_sharing(source: &str) -> bool {
    source == "preset sharing"
}

/// Applies `cfg` to the preset tables (before the config's `[modes]`
/// merge onto them); `None` when the sharing preset is off.
pub fn apply(
    tables: &mut Vec<(Mode, Value, String)>,
    cfg: &SharePrivacy,
    reg: &Registry,
) -> Option<Share> {
    if !tables.iter().any(|(_, _, s)| is_sharing(s)) {
        return None;
    }
    let mut items = Vec::new();
    for item in ShareItem::ALL {
        let Some((label, icon, hides, keys)) = table(item) else {
            continue;
        };
        let values = keys
            .iter()
            .filter_map(|k| {
                tables
                    .iter()
                    .filter(|(_, _, s)| is_sharing(s))
                    .find_map(|(_, v, _)| v["set"].get(k).cloned())
                    .map(|v| (k.clone(), v))
            })
            .collect();
        items.push(ItemDef {
            item,
            label,
            icon,
            hides,
            values,
            live: cfg.live.contains(&item),
            config: true,
        });
    }
    for d in items.iter().filter(|d| !cfg.hide.contains(&d.item)) {
        for (_, v, _) in tables.iter_mut().filter(|(_, _, s)| is_sharing(s)) {
            if let Some(set) = v.get_mut("set").and_then(Value::as_object_mut) {
                for (k, _) in &d.values {
                    set.remove(k);
                }
            }
        }
    }
    let window = tables.iter().position(|(m, ..)| m.name() == WINDOW);
    match (cfg.window_shares, window) {
        (WindowShares::Same, Some(i)) => {
            tables.remove(i);
        }
        (WindowShares::Relaxed, Some(i)) => {
            let shown = items
                .iter()
                .filter(|d| cfg.hide.contains(&d.item) && !cfg.hide_for_window.contains(&d.item));
            let mut set = serde_json::Map::new();
            for (k, _) in shown.flat_map(|d| &d.values) {
                let default = reg.settings.iter().find(|s| s.key == k);
                set.insert(
                    k.clone(),
                    default.map_or(Value::Bool(false), |s| s.default.clone()),
                );
            }
            tables[i].1["set"] = Value::Object(set);
        }
        (_, None) => {}
    }
    Some(Share {
        items,
        cfg: cfg.clone(),
    })
}

/// Whether config hides each item, once the config's `[modes]` are merged.
pub fn finish(share: &mut Share, modes: &[CMode]) {
    let preset: Vec<&CMode> = modes
        .iter()
        .filter(|m| m.source.starts_with("preset sharing") && m.mode.name() != WINDOW)
        .collect();
    for d in &mut share.items {
        d.config = !d.values.is_empty()
            && d.values
                .iter()
                .all(|(k, v)| preset.iter().any(|m| m.def.set.get(k) == Some(v)));
    }
}

/// The privacy warnings of `[privacy.share]` itself, and the keys they
/// cover (not warned about again key by key).
pub fn warnings(share: &Share) -> (Vec<String>, Vec<String>) {
    let mut out = Vec::new();
    let mut keys = Vec::new();
    for d in share
        .items
        .iter()
        .filter(|d| !share.cfg.hide.contains(&d.item))
    {
        out.push(format!(
            "[privacy.share] hide leaves out {}: a share shows it ({})",
            d.item.name(),
            d.hides
        ));
        keys.extend(d.values.iter().map(|(k, _)| k.clone()));
    }
    if share.cfg.window_shares == WindowShares::Relaxed {
        let shown: Vec<&str> = share
            .items
            .iter()
            .filter(|d| {
                share.cfg.hide.contains(&d.item) && !share.cfg.hide_for_window.contains(&d.item)
            })
            .map(|d| d.item.name())
            .collect();
        if !shown.is_empty() {
            out.push(format!(
                "[privacy.share] window_shares = \"relaxed\": a window-only share shows {} (Spectra's popups and widgets are not in a window capture on Hyprland 0.57.1)",
                shown.join(", ")
            ));
        }
    }
    (out, keys)
}
