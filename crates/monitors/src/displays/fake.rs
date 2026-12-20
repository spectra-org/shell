//! Fakes of the ports for the domain's tests.

use std::sync::{Arc, Mutex};

use spectra_core::displays::{DisplayBackend, Export, WorkspaceScheme};
use spectra_core::model::{Output, OutputSetting, VideoMode, WindowMove, WorkspaceMove};
use spectra_core::rt::BoxFuture;

use super::profiles::{LayoutStore, Store};

/// An output on, at 60 Hz and scale 1.
pub fn output(name: &str, serial: &str, w: i32, h: i32, x: i32, y: i32) -> Output {
    let mode = VideoMode {
        width: w,
        height: h,
        refresh: 60.0,
    };
    Output {
        description: format!("Make Model {name} {serial}"),
        make: "Make".into(),
        model: format!("Model {name}"),
        serial: serial.into(),
        modes: vec![mode.clone()],
        now: OutputSetting {
            output: name.into(),
            mode,
            x,
            y,
            ..OutputSetting::default()
        },
    }
}

/// What the fake compositor saw.
#[derive(Default, Debug)]
pub struct Seen {
    pub outputs: Vec<Output>,
    pub applied: Vec<Vec<OutputSetting>>,
    pub kept: Vec<Vec<OutputSetting>>,
    pub moves: Vec<WorkspaceMove>,
    pub windows: Vec<WindowMove>,
    pub scheme: WorkspaceScheme,
    pub loaded: Option<bool>,
}

/// A compositor that runs whatever it is told.
#[derive(Clone, Default)]
pub struct FakeBackend(pub Arc<Mutex<Seen>>);

impl FakeBackend {
    pub fn with(outputs: Vec<Output>) -> FakeBackend {
        let f = FakeBackend::default();
        f.0.lock().unwrap().outputs = outputs;
        f
    }
    pub fn seen(&self) -> std::sync::MutexGuard<'_, Seen> {
        self.0.lock().unwrap()
    }
}

impl DisplayBackend for FakeBackend {
    fn outputs(&self) -> BoxFuture<'static, anyhow::Result<Vec<Output>>> {
        let o = self.seen().outputs.clone();
        Box::pin(async move { Ok(o) })
    }
    fn apply(&self, settings: Vec<OutputSetting>) -> BoxFuture<'static, anyhow::Result<()>> {
        let mut s = self.seen();
        for set in &settings {
            if let Some(o) = s.outputs.iter_mut().find(|o| o.now.output == set.output) {
                o.now = set.clone();
            }
        }
        s.applied.push(settings);
        Box::pin(async { Ok(()) })
    }
    fn keep(
        &self,
        settings: Vec<OutputSetting>,
        _outputs: Vec<Output>,
    ) -> BoxFuture<'static, anyhow::Result<()>> {
        self.seen().kept.push(settings);
        Box::pin(async { Ok(()) })
    }
    fn kept_loaded(&self) -> BoxFuture<'static, Option<bool>> {
        let l = self.seen().loaded;
        Box::pin(async move { l })
    }
    fn move_workspaces(&self, moves: Vec<WorkspaceMove>) -> BoxFuture<'static, anyhow::Result<()>> {
        self.seen().moves.extend(moves);
        Box::pin(async { Ok(()) })
    }
    fn workspace_scheme(&self) -> BoxFuture<'static, WorkspaceScheme> {
        let s = self.seen().scheme.clone();
        Box::pin(async move { s })
    }
    fn move_windows(&self, moves: Vec<WindowMove>) -> BoxFuture<'static, anyhow::Result<()>> {
        self.seen().windows.extend(moves);
        Box::pin(async { Ok(()) })
    }
    fn include_line(&self) -> String {
        "include".into()
    }
    fn export(&self, settings: &[OutputSetting], _: &[Output], how: Export) -> String {
        format!("{how:?} {}", settings.len())
    }
}

/// A store in memory.
#[derive(Clone, Default)]
pub struct FakeStore(pub Arc<Mutex<Store>>);

impl LayoutStore for FakeStore {
    fn load(&self) -> Store {
        self.0.lock().unwrap().clone()
    }
    fn save(&self, store: &Store) {
        *self.0.lock().unwrap() = store.clone();
    }
}
