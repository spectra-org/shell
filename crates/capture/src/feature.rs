//! Screenshots, recording and game clips as one daemon feature: the
//! recorder is shared, and each part turns itself off without its runtime
//! directory.

use std::path::PathBuf;
use std::sync::Arc;

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::{CaptureInfo, ClipsInfo};

use crate::{
    MonitorsFn, RecordConfig, Recorder, ScreenshotConfig, adapters, clips, run_record,
    run_screenshot, state_file, system_tools, temp_dir,
};

pub struct CaptureFeature {
    screenshot: ScreenshotConfig,
    screenshot_temp: PathBuf,
    record: RecordConfig,
    record_state: PathBuf,
    recorder: Arc<dyn Recorder>,
    clips: clips::Config,
    monitors: MonitorsFn,
}

impl CaptureFeature {
    /// Fails on an unknown recorder.
    pub fn new(
        mut screenshot: ScreenshotConfig,
        mut record: RecordConfig,
        clips: clips::Config,
        monitors: MonitorsFn,
    ) -> anyhow::Result<Self> {
        let screenshot_temp = temp_dir().unwrap_or_else(|| {
            if screenshot.enable {
                eprintln!("screenshot: disabled: XDG_RUNTIME_DIR is unset");
                screenshot.enable = false;
            }
            PathBuf::new()
        });
        let record_state = state_file().unwrap_or_else(|| {
            if record.enable {
                eprintln!("record: disabled: XDG_RUNTIME_DIR is unset");
                record.enable = false;
            }
            PathBuf::new()
        });
        let recorder = adapters::recorder(&record.recorder)
            .ok_or_else(|| anyhow::anyhow!("record: unknown recorder {}", record.recorder))?;
        Ok(CaptureFeature {
            screenshot,
            screenshot_temp,
            record,
            record_state,
            recorder,
            clips,
            monitors,
        })
    }

    /// Screenshots are on (the config says so and the runtime dir is there).
    pub fn screenshot_on(&self) -> bool {
        self.screenshot.enable
    }

    /// Recording is on, as `screenshot_on`.
    pub fn record_on(&self) -> bool {
        self.record.enable
    }
}

impl Feature for CaptureFeature {
    fn name(&self) -> &'static str {
        "capture"
    }

    spectra_core::parts!(CaptureInfo, ClipsInfo);

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        let s = *self;
        Ok(vec![
            Box::pin(clips::run(ctx.bus.clone(), s.clips, s.recorder.clone())),
            Box::pin(run_screenshot(
                ctx.bus.clone(),
                s.screenshot,
                system_tools(),
                s.screenshot_temp,
                s.monitors.clone(),
            )),
            Box::pin(run_record(
                ctx.bus.clone(),
                s.record,
                s.recorder,
                system_tools(),
                s.record_state,
                s.monitors,
            )),
        ])
    }
}
