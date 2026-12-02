//! The Hyprland adapter as a daemon feature: windows, workspaces, monitors.

use spectra_core::bus::Event;
use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::reactions::{Names, Registry};

use crate::{Config, run};

pub struct HyprlandFeature(pub Config);

fn focus_of(e: &Event) -> Option<Option<&str>> {
    match e {
        Event::FocusChanged(c) => Some(c.as_deref()),
        _ => None,
    }
}

impl Feature for HyprlandFeature {
    fn name(&self) -> &'static str {
        "hyprland"
    }

    /// The focused window's class, never its title (009).
    fn reactions(&self) -> Registry {
        Registry::new()
            .condition::<Names>(
                "focus.class",
                "The focused window's class is one of these",
                |p, e| {
                    let c = focus_of(e)?;
                    let n = Names::from_params(p)?;
                    Some(c.is_some_and(|c| n.matches(c)))
                },
            )
            .trigger::<Names>(
                "focus.class",
                "A window of one of these classes takes the focus",
                |p, e| {
                    let c = focus_of(e)??;
                    Names::from_params(p)?
                        .matches(c)
                        .then(|| serde_json::json!({ "class": c }))
                },
            )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(ctx.bus.clone(), self.0))])
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::Value;

    #[test]
    fn focus_class_matches_without_case() {
        let r = HyprlandFeature(Default::default()).reactions();
        let (_, cond) = &r.conditions[0];
        let (_, trig) = &r.triggers[0];
        let p: Value = serde_json::json!(["Zoom", "teams-for-linux"]);
        let zoom = Event::FocusChanged(Some("zoom".into()));
        assert_eq!(cond(&p, &zoom), Some(true));
        assert_eq!(cond(&p, &Event::FocusChanged(None)), Some(false));
        assert_eq!(cond(&p, &Event::LockChanged(true)), None);
        assert_eq!(trig(&p, &zoom), Some(serde_json::json!({"class": "zoom"})));
        assert_eq!(trig(&serde_json::json!("kitty"), &zoom), None);
    }
}
