//! `[designs.<name>.layout]` (198): each design's slots and the ids in them.
//! Minimal's slots are `bar` and `osd`; unset, `[bar] entries` and
//! `[osd] entries` fill them.

use anyhow::bail;
use serde::{Deserialize, Serialize};

/// A slot's item: an id (an indicator, a view, a keyword like `spacer`), or
/// a group of ids the design draws as one (minimal: one pill).
#[derive(Deserialize, Serialize, Debug, Clone, PartialEq, schemars::JsonSchema)]
#[serde(untagged)]
pub enum Entry {
    Id(String),
    Group(Vec<String>),
}

impl From<&str> for Entry {
    fn from(s: &str) -> Self {
        Entry::Id(s.to_string())
    }
}

impl From<String> for Entry {
    fn from(s: String) -> Self {
        Entry::Id(s)
    }
}

/// `entries` with its groups flattened, and each group's `[first, last]`
/// index into the flat list.
pub fn flatten(entries: &[Entry]) -> (Vec<String>, Vec<[usize; 2]>) {
    let mut flat = Vec::new();
    let mut groups = Vec::new();
    for e in entries {
        match e {
            Entry::Id(id) => flat.push(id.clone()),
            Entry::Group(ids) => {
                if ids.is_empty() {
                    continue;
                }
                groups.push([flat.len(), flat.len() + ids.len() - 1]);
                flat.extend(ids.iter().cloned());
            }
        }
    }
    (flat, groups)
}

/// Every id in `entries`, groups flattened.
pub fn ids(entries: &[Entry]) -> impl Iterator<Item = &String> {
    entries.iter().flat_map(|e| match e {
        Entry::Id(id) => std::slice::from_ref(id),
        Entry::Group(ids) => ids.as_slice(),
    })
}

/// Any id goes (a user's node fills it as well as a shipped one; the shell
/// warns for one nothing fills); ids are not empty, a group holds one at
/// least and no `spacer`.
pub fn check(entries: &[Entry]) -> anyhow::Result<()> {
    for e in entries {
        match e {
            Entry::Id(id) if id.is_empty() => bail!("an entry is empty"),
            Entry::Group(ids) if ids.is_empty() => bail!("a group is empty"),
            Entry::Group(ids) if ids.iter().any(String::is_empty) => {
                bail!("an entry in a group is empty")
            }
            Entry::Group(ids) if ids.iter().any(|i| i == "spacer") => {
                bail!("a group can't hold \"spacer\"")
            }
            _ => {}
        }
    }
    Ok(())
}

/// `[designs]`: each design's own settings.
#[derive(Deserialize, Debug, Clone, Default, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Designs {
    /// `[designs.minimal]`: the minimal design.
    pub minimal: Design,
}

#[derive(Deserialize, Debug, Clone, Default, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Design {
    /// `[designs.<name>.layout]`: what goes into the design's slots.
    pub layout: Layout,
}

/// A design's slots and what goes into them, in order.
#[derive(Deserialize, Debug, Clone, Default, PartialEq, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Layout {
    /// The bar, top to bottom: indicator and view ids (`workspaces`, `clock`,
    /// `audio`, a user node's id …), `spacer` (takes the free space), and
    /// groups: an array of ids drawn as one pill (`["wifi", "bluetooth",
    /// "battery"]`). Unset: `[bar] entries`, which it replaces when both are set.
    pub bar: Option<Vec<Entry>>,
    /// The OSD, in order: level ids (`volume`, `mic`, `brightness`,
    /// `keyboard`, a user node's id …). Unset: `[osd] entries`, which it
    /// replaces when both are set.
    pub osd: Option<Vec<String>>,
    /// `[[designs.<name>.layout.monitors]]`: a monitor's own slots; the first
    /// whose `match` fits applies (over `[[bar.monitors]] entries`).
    pub monitors: Vec<MonitorLayout>,
}

#[derive(Deserialize, Debug, Clone, PartialEq, schemars::JsonSchema)]
#[serde(deny_unknown_fields)]
pub struct MonitorLayout {
    /// The monitor: a role (`main`, `comms`, `media`), a port name (`DP-3`) or
    /// `desc:<description prefix>`.
    #[serde(rename = "match")]
    pub matcher: String,
    /// This monitor's bar (replaces the layout's `bar` whole).
    pub bar: Vec<Entry>,
}

impl Layout {
    pub fn validate(&self) -> anyhow::Result<()> {
        if let Some(bar) = &self.bar {
            check(bar).map_err(|e| anyhow::anyhow!("designs.minimal.layout.bar: {e}"))?;
        }
        if self.osd.iter().flatten().any(String::is_empty) {
            bail!("designs.minimal.layout.osd: an entry is empty");
        }
        for (i, m) in self.monitors.iter().enumerate() {
            let at = format!("designs.minimal.layout.monitors[{i}]");
            if m.matcher.is_empty() || m.matcher == "desc:" {
                bail!("{at}: match {:?} is not a valid monitor spec", m.matcher);
            }
            check(&m.bar).map_err(|e| anyhow::anyhow!("{at}: {e}"))?;
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn designs(t: &str) -> Designs {
        toml::from_str(t).unwrap()
    }

    #[test]
    fn groups_are_arrays_and_flatten() {
        let d = designs(
            "[minimal.layout]\nbar = [\"workspaces\", \"spacer\", [\"wifi\", \"bluetooth\", \"battery\"], \"clock\"]\n\
             [[minimal.layout.monitors]]\nmatch = \"DP-1\"\nbar = [\"clock\"]\n",
        );
        let bar = d.minimal.layout.bar.clone().unwrap();
        let (flat, groups) = flatten(&bar);
        assert_eq!(
            flat,
            [
                "workspaces",
                "spacer",
                "wifi",
                "bluetooth",
                "battery",
                "clock"
            ]
        );
        assert_eq!(groups, [[2, 4]]);
        assert_eq!(d.minimal.layout.monitors[0].matcher, "DP-1");
        assert_eq!(ids(&bar).count(), 6);
        d.minimal.layout.validate().unwrap();
    }

    #[test]
    fn any_id_goes_but_not_empty_ones() {
        assert!(check(&["my-node".into(), "tray:chat".into()]).is_ok());
        let bad: &[(&str, &str)] = &[
            (
                "bar = [\"\"]",
                "designs.minimal.layout.bar: an entry is empty",
            ),
            ("bar = [[]]", "designs.minimal.layout.bar: a group is empty"),
            (
                "bar = [[\"a\", \"spacer\"]]",
                "designs.minimal.layout.bar: a group can't hold \"spacer\"",
            ),
            (
                "osd = [\"\"]",
                "designs.minimal.layout.osd: an entry is empty",
            ),
            (
                "[[monitors]]\nmatch = \"\"\nbar = []",
                "designs.minimal.layout.monitors[0]: match",
            ),
        ];
        for (t, want) in bad {
            let l: Layout = toml::from_str(t).unwrap();
            let e = l.validate().unwrap_err().to_string();
            assert!(e.starts_with(want), "{t:?} -> {e:?}");
        }
        assert!(toml::from_str::<Layout>("bar = [[[\"a\"]]]").is_err());
        assert!(toml::from_str::<Layout>("lock = []").is_err());
    }

    #[test]
    fn unset_is_empty() {
        let d = designs("");
        assert_eq!(d.minimal.layout, Layout::default());
        assert!(d.minimal.layout.bar.is_none());
    }
}
