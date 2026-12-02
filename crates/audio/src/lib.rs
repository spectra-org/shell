//! The daemon's audio facts for reactions (127): which apps record from a
//! microphone (PipeWire capture streams, app names only).

pub mod capture;
pub mod watch;

use spectra_core::bus::Event;
use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::reactions::{Names, Registry};

/// `audio.capture`: which apps.
#[derive(serde::Deserialize, schemars::JsonSchema)]
#[serde(deny_unknown_fields)]
pub struct CaptureParams {
    /// App names (PipeWire's application.name, application.process.binary
    /// or application.id), e.g. `"vesktop"` or `["discord", "teams-for-linux"]`.
    pub app: Names,
}

fn app_of(p: &serde_json::Value) -> Option<Names> {
    serde_json::from_value::<CaptureParams>(p.clone())
        .ok()
        .map(|c| c.app)
}

pub struct AudioFeature;

impl Feature for AudioFeature {
    fn name(&self) -> &'static str {
        "audio"
    }

    fn reactions(&self) -> Registry {
        Registry::new()
            .condition::<CaptureParams>(
                "audio.capture",
                "One of these apps records from a microphone",
                |p, e| match e {
                    Event::AudioCapture { apps, .. } => {
                        let n = app_of(p)?;
                        Some(apps.iter().any(|a| n.matches(a)))
                    }
                    _ => None,
                },
            )
            .trigger::<CaptureParams>(
                "audio.capture",
                "One of these apps starts recording from a microphone",
                |p, e| match e {
                    Event::AudioCapture { started, .. } => {
                        let n = app_of(p)?;
                        let app = started.iter().find(|a| n.matches(a))?;
                        Some(serde_json::json!({ "app": app }))
                    }
                    _ => None,
                },
            )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(watch::run(ctx.bus.clone()))])
    }
}
