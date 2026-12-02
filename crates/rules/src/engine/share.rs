//! What one share shows or hides for itself (130): the `share-override`
//! mode's settings, changed at run time, never saved, cleared when the
//! share ends; `state.share_privacy` for the card and the chip.

use std::collections::BTreeMap;

use serde::Serialize;
use serde_json::Value;
use spectra_core::bus::Event;
use spectra_core::protocol::PrivacyOp;
use spectra_core::rt::time::Instant;

use super::{Engine, Out};
use crate::compile::share::{HOLD, ItemDef, OVERRIDE, WINDOW};
use crate::model::ShareItem;

/// One item changed for this share.
#[derive(Clone, Debug, PartialEq)]
pub struct Override {
    pub hidden: bool,
    /// card, key or cli.
    pub by: String,
    /// Local time, `HH:MM:SS`.
    pub at: String,
}

/// `state.share_privacy`.
#[derive(Clone, Debug, Default, PartialEq, Serialize)]
pub struct SharePrivacyInfo {
    /// A share is on: items in `live` may change.
    pub active: bool,
    /// The first moment of a share, before it is confirmed: all hidden,
    /// nothing may change yet.
    pub held: bool,
    /// Something differs from config for this share.
    pub changed: bool,
    /// Something is shown during this share (the chip's dot).
    pub shown: bool,
    pub items: Vec<ItemInfo>,
}

#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct ItemInfo {
    pub name: &'static str,
    pub label: String,
    pub icon: String,
    /// What hiding it hides, in a line.
    pub hides: String,
    pub hidden: bool,
    /// What config says.
    pub config: bool,
    /// `config`, `override` (this share) or `window` (a relaxed window share).
    pub source: &'static str,
    /// card, key or cli (an override only).
    pub by: Option<String>,
    pub at: Option<String>,
    pub live: bool,
}

spectra_core::part!(SharePrivacyInfo = "share_privacy");

fn reply(ok: bool, error: Option<String>, part: &SharePrivacyInfo) -> Value {
    serde_json::json!({ "ok": ok, "error": error, "share_privacy": part })
}

fn now_hms() -> String {
    chrono::Local::now().format("%H:%M:%S").to_string()
}

impl Engine {
    fn mode_on(&self, name: &str) -> Option<usize> {
        let i = self.c.modes.iter().position(|m| m.mode.name() == name)?;
        self.modes[i].active.then_some(i)
    }

    /// A `privacy_override` request: the reply, and what changed.
    pub(super) fn privacy(
        &mut self,
        id: u64,
        op: PrivacyOp,
        names: &[String],
        by: &str,
        now: Instant,
    ) -> Vec<Out> {
        let res = self.privacy_change(op, names, by);
        let mut out = match res {
            Ok(true) => self.recompute(now, &[]),
            _ => Vec::new(),
        };
        let part = self.share_info();
        let (ok, error) = match res {
            Ok(_) => (true, None),
            Err(e) => (false, Some(e)),
        };
        out.push(Out::Publish(Event::PrivacyReply {
            id,
            reply: std::sync::Arc::new(reply(ok, error, &part)),
        }));
        out
    }

    /// `Ok(true)`: the overrides changed.
    fn privacy_change(
        &mut self,
        op: PrivacyOp,
        names: &[String],
        by: &str,
    ) -> Result<bool, String> {
        let Some(share) = &self.c.share else {
            return Err("the sharing preset is off ([reactions] presets)".into());
        };
        if op == PrivacyOp::Status {
            return Ok(false);
        }
        if self.mode_on(OVERRIDE).is_none() {
            return Err(if self.mode_on(HOLD).is_some() {
                "the share is not confirmed yet (hold); everything stays hidden".into()
            } else {
                "no share; defaults are [privacy.share] in config".into()
            });
        }
        if op == PrivacyOp::Reset {
            if self.overrides.is_empty() {
                return Ok(false);
            }
            self.overrides.clear();
            eprintln!("privacy: back to config for this share ({by})");
            self.apply_overrides();
            return Ok(true);
        }
        let mut items = Vec::new();
        for n in names {
            if n == "all" {
                items.extend(share.items.iter().filter(|d| d.live).map(|d| d.item));
                continue;
            }
            let Some(d) =
                ShareItem::parse(n).and_then(|i| share.items.iter().find(|d| d.item == i))
            else {
                let all: Vec<&str> = share.items.iter().map(|d| d.item.name()).collect();
                return Err(format!("no item {n:?} ({}, all)", all.join(", ")));
            };
            if !d.live {
                return Err(format!(
                    "{n} is set in config (not in [privacy.share] live)"
                ));
            }
            items.push(d.item);
        }
        if items.is_empty() {
            return Err("name an item or all".into());
        }
        let hidden = op == PrivacyOp::Hide;
        let at = now_hms();
        let mut changed = false;
        for item in items {
            let base = self.hidden_without_override(item);
            let next = (base != hidden).then(|| Override {
                hidden,
                by: by.to_string(),
                at: at.clone(),
            });
            let was = self.overrides.get(&item).map(|o| o.hidden);
            if was == next.as_ref().map(|o| o.hidden) {
                continue;
            }
            changed = true;
            let how = if hidden { "hidden" } else { "shown" };
            match next {
                Some(o) => {
                    self.overrides.insert(item, o);
                    eprintln!("privacy: {} {how} for this share ({by})", item.name());
                }
                None => {
                    self.overrides.remove(&item);
                    eprintln!("privacy: {} {how} as in config ({by})", item.name());
                }
            }
        }
        if changed {
            self.apply_overrides();
        }
        Ok(changed)
    }

    /// The override mode's `set` from the overrides.
    pub(super) fn apply_overrides(&mut self) {
        let Some(i) = self.c.modes.iter().position(|m| m.mode.name() == OVERRIDE) else {
            return;
        };
        let Some(share) = &self.c.share else {
            return;
        };
        let mut set = self.override_base.clone();
        let mut sources = BTreeMap::new();
        for d in &share.items {
            let Some(o) = self.overrides.get(&d.item) else {
                continue;
            };
            for (k, v) in &d.values {
                let value = if o.hidden {
                    v.clone()
                } else {
                    self.c
                        .registry
                        .settings
                        .iter()
                        .find(|s| s.key == k)
                        .map_or(Value::Bool(false), |s| s.default.clone())
                };
                set.insert(k.clone(), value);
                sources.insert(k.clone(), format!("override ({}, {})", o.by, o.at));
            }
        }
        let m = &mut self.c.modes[i];
        m.def.set = set;
        m.set_sources = sources;
    }

    /// Clears this share's changes once the override mode is off.
    pub(super) fn end_overrides(&mut self) {
        if self.overrides.is_empty() || self.mode_on(OVERRIDE).is_some() {
            return;
        }
        self.overrides.clear();
        eprintln!("privacy: the share is over; back to config");
        self.apply_overrides();
    }

    fn item_hidden(
        d: &ItemDef,
        resolved: &BTreeMap<String, (Value, Option<spectra_core::model::Mode>)>,
    ) -> bool {
        !d.values.is_empty()
            && d.values
                .iter()
                .all(|(k, v)| resolved.get(k).is_some_and(|(r, _)| r == v))
    }

    fn hidden_without_override(&self, item: ShareItem) -> bool {
        let resolved = self.resolved_without(Some(OVERRIDE));
        self.c
            .share
            .as_ref()
            .and_then(|s| s.items.iter().find(|d| d.item == item))
            .is_some_and(|d| Self::item_hidden(d, &resolved))
    }

    /// `state.share_privacy` now.
    pub(super) fn share_info(&self) -> SharePrivacyInfo {
        let Some(share) = &self.c.share else {
            return SharePrivacyInfo::default();
        };
        let active = self.mode_on(OVERRIDE).is_some();
        let held = !active && self.mode_on(HOLD).is_some();
        let resolved = self.resolved();
        let items: Vec<ItemInfo> = share
            .items
            .iter()
            .map(|d| {
                let o = self.overrides.get(&d.item);
                let hidden = if active {
                    Self::item_hidden(d, &resolved)
                } else {
                    d.config
                };
                let by_window = active
                    && d.values.iter().any(|(k, _)| {
                        resolved
                            .get(k)
                            .is_some_and(|(_, by)| by.as_ref().is_some_and(|m| m.name() == WINDOW))
                    });
                ItemInfo {
                    name: d.item.name(),
                    label: d.label.clone(),
                    icon: d.icon.clone(),
                    hides: d.hides.clone(),
                    hidden,
                    config: d.config,
                    source: match (o, by_window) {
                        (Some(_), _) => "override",
                        (None, true) => "window",
                        (None, false) => "config",
                    },
                    by: o.map(|o| o.by.clone()),
                    at: o.map(|o| o.at.clone()),
                    live: d.live,
                }
            })
            .collect();
        SharePrivacyInfo {
            active,
            held,
            changed: !self.overrides.is_empty(),
            shown: active && items.iter().any(|i| !i.hidden),
            items,
        }
    }

    /// `state.share_privacy`, when it changed.
    pub(super) fn share_part(&mut self) -> Option<Out> {
        self.c.share.as_ref()?;
        let info = self.share_info();
        if self.share_published.as_ref() == Some(&info) {
            return None;
        }
        self.share_published = Some(info.clone());
        Some(Out::Publish(Event::slice(info)))
    }
}
