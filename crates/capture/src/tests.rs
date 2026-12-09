use std::io;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{CaptureInfo, CaptureMonitor};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::Notify;

use crate::config::{After, RECORDERS, RecordConfig, ScreenshotConfig, expand_tilde};
use crate::names;
use crate::screenshot::{MonitorsFn, run_with};
use crate::tools::{BoxFuture, Tools};

// ---- config ----

fn shot_cfg(toml: &str) -> Result<ScreenshotConfig, String> {
    let c: ScreenshotConfig = toml::from_str(toml).map_err(|e| e.to_string())?;
    c.validate().map_err(|e| e.to_string())?;
    Ok(c)
}

fn rec_cfg(toml: &str) -> Result<RecordConfig, String> {
    let c: RecordConfig = toml::from_str(toml).map_err(|e| e.to_string())?;
    c.validate().map_err(|e| e.to_string())?;
    Ok(c)
}

fn home() -> Option<PathBuf> {
    std::env::var_os("HOME").map(PathBuf::from)
}

#[test]
fn defaults() {
    let s = shot_cfg("").unwrap();
    assert!(s.enable);
    assert_eq!(s.after, vec![After::Clipboard]);
    let r = rec_cfg("").unwrap();
    assert!(r.enable);
    assert_eq!(r.recorder, "gpu-screen-recorder");
    assert!(r.extra_args.is_empty());
    if let Some(h) = home() {
        assert_eq!(s.dir, h.join("Pictures/Screenshots"));
        assert_eq!(r.dir, h.join("Videos/Recordings"));
    }
}

#[test]
fn after_string_or_list() {
    assert_eq!(
        shot_cfg("after = \"editor\"").unwrap().after,
        vec![After::Editor]
    );
    assert_eq!(
        shot_cfg("after = [\"file\", \"clipboard\"]").unwrap().after,
        vec![After::File, After::Clipboard]
    );
    assert!(shot_cfg("after = \"printer\"").is_err());
}

#[test]
fn after_empty_or_duplicate_fails() {
    let e = shot_cfg("after = []").unwrap_err();
    assert!(e.starts_with("screenshot: after"), "{e}");
    let e = shot_cfg("after = [\"file\", \"file\"]").unwrap_err();
    assert!(
        e.starts_with("screenshot: after") && e.contains("twice"),
        "{e}"
    );
}

#[test]
fn empty_dir_fails() {
    let e = shot_cfg("dir = \"\"").unwrap_err();
    assert!(e.starts_with("screenshot: dir"), "{e}");
    let e = rec_cfg("dir = \"\"").unwrap_err();
    assert!(e.starts_with("record: dir"), "{e}");
}

#[test]
fn tilde_expands() {
    let h = Path::new("/home/x");
    assert_eq!(expand_tilde("~/Pics", Some(h)), Path::new("/home/x/Pics"));
    assert_eq!(expand_tilde("~", Some(h)), h);
    assert_eq!(expand_tilde("/abs/~/x", Some(h)), Path::new("/abs/~/x"));
    assert_eq!(expand_tilde("~/Pics", None), Path::new("~/Pics"));
    if let Some(h) = home() {
        assert_eq!(shot_cfg("dir = \"~/a/b\"").unwrap().dir, h.join("a/b"));
        assert_eq!(rec_cfg("dir = \"~/v\"").unwrap().dir, h.join("v"));
    }
    // Without HOME an unexpanded `~/` is refused rather than made a relative dir.
    let c = ScreenshotConfig {
        dir: PathBuf::from("~/Pics"),
        ..Default::default()
    };
    assert!(c.validate().unwrap_err().to_string().contains("HOME"));
}

#[test]
fn unknown_key_fails() {
    assert!(
        shot_cfg("afterr = \"file\"")
            .unwrap_err()
            .contains("afterr")
    );
    assert!(rec_cfg("extra = []").unwrap_err().contains("extra"));
}

#[test]
fn unknown_recorder_names_choices() {
    let e = rec_cfg("recorder = \"obs\"").unwrap_err();
    assert!(e.starts_with("record: "), "{e}");
    assert!(
        e.contains("\"obs\"") && e.contains(&RECORDERS.join(", ")),
        "{e}"
    );
}

#[test]
fn temp_names() {
    for ok in ["pick-1-2.png", "a.b_c.png", "monitor-20260101120000.png"] {
        assert!(names::valid_temp_name(ok), "{ok}");
    }
    for bad in [
        "",
        ".png",
        "x.PNG",
        "x.png.txt",
        "../x.png",
        "a/b.png",
        ".h.png",
        "a b.png",
        "..png",
        "x\0.png",
    ] {
        assert!(!names::valid_temp_name(bad), "{bad:?}");
    }
}

// ---- fake tools ----

#[derive(Debug, Clone, PartialEq)]
enum Call {
    Run(Vec<String>),
    Stdin(Vec<String>, PathBuf),
    Spawn(Vec<String>, Vec<(String, String)>),
    App(String, Vec<String>),
}

#[derive(Default)]
struct State {
    calls: Mutex<Vec<Call>>,
    /// What notify-send prints (the chosen action id).
    reply: Mutex<String>,
    /// Programs that fail.
    fail: Mutex<Vec<String>>,
    /// Programs that wait for `gate` (never opened = hang forever).
    hang: Mutex<Vec<String>>,
    gate: Notify,
    /// What slurp prints.
    slurp: Mutex<String>,
    /// What each `run_stdin` got on stdin.
    stdin_seen: Mutex<Vec<String>>,
    /// A file, and whether it existed at each notify-send.
    notify_watch: Mutex<Option<PathBuf>>,
    notify_saw: Mutex<Vec<bool>>,
}

#[derive(Clone, Default)]
struct Fake(Arc<State>);

const STAMP: &str = "20260101120000";

impl Fake {
    fn record(&self, c: Call) {
        self.0.calls.lock().unwrap().push(c);
    }

    async fn behave(&self, prog: &str) -> io::Result<()> {
        if self.0.hang.lock().unwrap().iter().any(|p| p == prog) {
            self.0.gate.notified().await;
        }
        if self.0.fail.lock().unwrap().iter().any(|p| p == prog) {
            return Err(io::Error::other(format!("{prog} fake failure")));
        }
        Ok(())
    }

    fn argvs(&self, prog: &str) -> Vec<Vec<String>> {
        self.0
            .calls
            .lock()
            .unwrap()
            .iter()
            .map(|c| match c {
                Call::Run(a) | Call::Stdin(a, _) | Call::Spawn(a, _) | Call::App(_, a) => a.clone(),
            })
            .filter(|a| a[0] == prog)
            .collect()
    }

    fn count(&self) -> usize {
        self.0.calls.lock().unwrap().len()
    }
}

impl Tools for Fake {
    fn run(&self, argv: Vec<String>) -> BoxFuture<'static, io::Result<String>> {
        let me = self.clone();
        Box::pin(async move {
            me.record(Call::Run(argv.clone()));
            let prog = argv[0].as_str();
            if prog == "date" {
                return Ok(format!("{STAMP}\n"));
            }
            if prog == "notify-send" {
                let saw =
                    me.0.notify_watch
                        .lock()
                        .unwrap()
                        .as_ref()
                        .map(|p| p.exists());
                me.0.notify_saw.lock().unwrap().extend(saw);
            }
            me.behave(prog).await?;
            if prog == "grim" {
                std::fs::write(argv.last().unwrap(), b"png")?;
            }
            Ok(match prog {
                "notify-send" if has(&argv, "-p") => "42\n".to_string(),
                "notify-send" => format!("{}\n", me.0.reply.lock().unwrap()),
                "slurp" => me.0.slurp.lock().unwrap().clone(),
                _ => String::new(),
            })
        })
    }

    fn run_stdin(&self, argv: Vec<String>, file: PathBuf) -> BoxFuture<'static, io::Result<()>> {
        let me = self.clone();
        Box::pin(async move {
            let seen = std::fs::read_to_string(&file).unwrap_or_default();
            me.0.stdin_seen.lock().unwrap().push(seen);
            me.record(Call::Stdin(argv.clone(), file));
            me.behave(&argv[0]).await
        })
    }

    fn spawn_wait(
        &self,
        argv: Vec<String>,
        env: Vec<(String, String)>,
    ) -> BoxFuture<'static, io::Result<()>> {
        let me = self.clone();
        Box::pin(async move {
            me.record(Call::Spawn(argv.clone(), env));
            me.behave(&argv[0]).await
        })
    }

    fn spawn_app(&self, name: &str, argv: Vec<String>) -> BoxFuture<'static, io::Result<()>> {
        let me = self.clone();
        let name = name.to_string();
        Box::pin(async move {
            me.record(Call::App(name, argv.clone()));
            me.behave(&argv[0]).await
        })
    }
}

// ---- harness ----

fn mon(name: &str, focused: bool) -> CaptureMonitor {
    CaptureMonitor {
        name: name.into(),
        x: 0,
        y: 0,
        width: 1920,
        height: 1080,
        scale: 1.0,
        refresh_hz: 60.0,
        focused,
    }
}

struct H {
    fake: Fake,
    bus: Bus,
    tmp: tempfile::TempDir,
    temp: PathBuf,
    dir: PathBuf,
}

fn cfg_with(tmp: &Path, after: Vec<After>) -> ScreenshotConfig {
    ScreenshotConfig {
        enable: true,
        after,
        dir: tmp.join("pictures"),
    }
}

impl H {
    fn new() -> H {
        let tmp = tempfile::tempdir().unwrap();
        H {
            fake: Fake::default(),
            bus: Bus::new(),
            temp: tmp.path().join("run/spectra/shots"),
            dir: tmp.path().join("pictures"),
            tmp,
        }
    }

    /// Starts the module and waits for its first `CaptureInfoChanged`.
    async fn start(&self, cfg: ScreenshotConfig, monitors: Vec<CaptureMonitor>) -> CaptureInfo {
        let m: MonitorsFn = Arc::new(move || {
            let m = monitors.clone();
            Box::pin(async move { Ok(m) })
        });
        self.start_with(cfg, m).await
    }

    async fn start_with(&self, cfg: ScreenshotConfig, m: MonitorsFn) -> CaptureInfo {
        let mut rx = self.bus.subscribe();
        spectra_core::rt::spawn(run_with(
            self.bus.clone(),
            cfg,
            Arc::new(self.fake.clone()),
            self.temp.clone(),
            m,
        ));
        loop {
            if let Some(i) = rx.recv().await.unwrap().part::<CaptureInfo>() {
                return (*i).clone();
            }
        }
    }

    async fn go(&self, after: Vec<After>) {
        let cfg = cfg_with(self.tmp.path(), after);
        self.start(cfg, vec![]).await;
    }

    fn shot(&self, name: &str) -> PathBuf {
        let p = self.temp.join(name);
        std::fs::write(&p, b"png").unwrap();
        self.bus.publish(Event::Client(ClientMsg::ScreenshotTaken {
            file: name.into(),
        }));
        p
    }

    fn saved(&self) -> Vec<String> {
        let mut v: Vec<String> = std::fs::read_dir(&self.dir)
            .map(|d| {
                d.map(|e| e.unwrap().file_name().to_string_lossy().into_owned())
                    .collect()
            })
            .unwrap_or_default();
        v.sort();
        v
    }
}

async fn until(what: &str, mut f: impl FnMut() -> bool) {
    for _ in 0..2000 {
        if f() {
            return;
        }
        spectra_core::rt::time::sleep(Duration::from_millis(1)).await;
    }
    panic!("timed out waiting for {what}");
}

async fn settle() {
    spectra_core::rt::time::sleep(Duration::from_millis(200)).await;
}

fn has(argv: &[String], s: &str) -> bool {
    argv.iter().any(|a| a == s)
}

// ---- flow ----

#[spectra_core::rt::test(paused)]
async fn clipboard_default_copies_and_notifies() {
    let h = H::new();
    h.go(vec![After::Clipboard]).await;
    let p = h.shot("pick-1-2.png");
    until("temp removed", || !p.exists()).await;
    let calls = h.fake.0.calls.lock().unwrap().clone();
    assert!(
        calls.contains(&Call::Stdin(
            ["wl-copy", "--type", "image/png"]
                .map(String::from)
                .to_vec(),
            p.clone()
        ))
    );
    let n = &h.fake.argvs("notify-send")[0];
    assert_eq!(&n[..3], ["notify-send", "-a", "spectra"]);
    assert!(has(n, &format!("string:image-path:{}", p.display())));
    assert!(has(n, "--action=edit=Edit") && has(n, "--action=save=Save"));
    assert_eq!(
        &n[n.len() - 2..],
        ["Screenshot taken", "Copied to clipboard"]
    );
    assert!(h.saved().is_empty());
}

#[spectra_core::rt::test(paused)]
async fn both_copies_and_opens_editor_no_notification() {
    let h = H::new();
    h.go(vec![After::Clipboard, After::Editor]).await;
    let p = h.shot("pick-1-2.png");
    until("temp removed", || !p.exists()).await;
    assert_eq!(h.fake.argvs("wl-copy").len(), 1);
    assert_eq!(
        h.fake.argvs("swappy"),
        vec![vec![
            "swappy".to_string(),
            "-f".into(),
            p.to_string_lossy().into()
        ]]
    );
    assert!(h.fake.argvs("notify-send").is_empty());
}

#[spectra_core::rt::test(paused)]
async fn file_saves_without_overwriting() {
    let h = H::new();
    h.go(vec![After::File]).await;
    std::fs::create_dir_all(&h.dir).unwrap();
    std::fs::write(h.dir.join(format!("{STAMP}.png")), b"mine").unwrap();
    let p = h.shot("pick-1-2.png");
    until("temp removed", || !p.exists()).await;
    assert_eq!(
        h.saved(),
        vec![format!("{STAMP}-1.png"), format!("{STAMP}.png")]
    );
    assert_eq!(
        std::fs::read(h.dir.join(format!("{STAMP}.png"))).unwrap(),
        b"mine"
    );
    assert_eq!(
        std::fs::read(h.dir.join(format!("{STAMP}-1.png"))).unwrap(),
        b"png"
    );
    let n = &h.fake.argvs("notify-send")[0];
    assert_eq!(
        n.last().unwrap(),
        &format!(
            "Saved to {}",
            h.dir.join(format!("{STAMP}-1.png")).display()
        )
    );
    // The picture is the kept file: the temp one goes right after.
    let kept = h.dir.join(format!("{STAMP}-1.png"));
    assert!(has(n, &format!("string:image-path:{}", kept.display())));
    // `file` already saved it: no Save button.
    assert!(!has(n, "--action=save=Save") && h.fake.argvs("wl-copy").is_empty());
}

#[spectra_core::rt::test(paused)]
async fn save_action_saves_once() {
    let h = H::new();
    *h.fake.0.reply.lock().unwrap() = "save".into();
    h.go(vec![After::Clipboard]).await;
    let p = h.shot("pick-1-2.png");
    until("temp removed", || !p.exists()).await;
    assert_eq!(h.saved(), vec![format!("{STAMP}.png")]);
    let n = h.fake.argvs("notify-send");
    assert_eq!(n.len(), 2);
    let kept = h.dir.join(format!("{STAMP}.png"));
    assert!(has(&n[1], &format!("string:image-path:{}", kept.display())));
    assert_eq!(
        &n[1][n[1].len() - 2..],
        [
            "Screenshot saved".to_string(),
            format!("Saved to {}", kept.display())
        ]
    );
    assert_eq!(h.fake.argvs("wl-copy").len(), 1);
}

#[spectra_core::rt::test(paused)]
async fn edit_action_opens_swappy() {
    let h = H::new();
    *h.fake.0.reply.lock().unwrap() = "edit".into();
    h.go(vec![After::Clipboard]).await;
    let p = h.shot("pick-1-2.png");
    until("temp removed", || !p.exists()).await;
    assert_eq!(h.fake.argvs("swappy").len(), 1);
    assert!(h.saved().is_empty());
}

#[spectra_core::rt::test(paused)]
async fn taken_refuses_bad_names() {
    let h = H::new();
    h.go(vec![After::Clipboard]).await;
    let outside = h.tmp.path().join("secret.png");
    std::fs::write(&outside, b"secret").unwrap();
    std::os::unix::fs::symlink(&outside, h.temp.join("evil.png")).unwrap();
    for f in [
        "../secret.png",
        "a/b.png",
        "x.txt",
        ".png",
        "missing.png",
        "evil.png",
        outside.to_str().unwrap(),
    ] {
        h.bus
            .publish(Event::Client(ClientMsg::ScreenshotTaken { file: f.into() }));
    }
    settle().await;
    assert_eq!(h.fake.count(), 0);
    assert!(outside.exists());
}

#[spectra_core::rt::test(paused)]
async fn monitor_uses_focused_name() {
    let h = H::new();
    let cfg = cfg_with(h.tmp.path(), vec![After::Clipboard]);
    h.start(cfg, vec![mon("DP-1", false), mon("HDMI-A-1", true)])
        .await;
    let mut rx = h.bus.subscribe();
    h.bus.publish(Event::Client(ClientMsg::ScreenshotMonitor));
    until("grim and copy", || !h.fake.argvs("wl-copy").is_empty()).await;
    let file = h.temp.join(format!("monitor-{STAMP}.png"));
    let mut own = Vec::new();
    while let Ok(ev) = rx.try_recv() {
        if let Event::OwnCapture { monitors, .. } = ev {
            own.push(monitors);
        }
    }
    assert_eq!(
        own,
        vec![vec!["HDMI-A-1".to_string()]],
        "grim is not a share"
    );
    assert_eq!(
        h.fake.argvs("grim"),
        vec![vec![
            "grim".to_string(),
            "-o".into(),
            "HDMI-A-1".into(),
            file.to_string_lossy().into()
        ]]
    );
    until("temp removed", || !file.exists()).await;
}

#[spectra_core::rt::test(paused)]
async fn screenshot_of_named_monitor() {
    let h = H::new();
    let cfg = cfg_with(h.tmp.path(), vec![After::Clipboard]);
    h.start(cfg, vec![mon("DP-1", false), mon("HDMI-A-1", true)])
        .await;
    h.bus.publish(Event::Client(ClientMsg::ScreenshotOf {
        monitor: "DP-1".into(),
    }));
    until("grim", || !h.fake.argvs("grim").is_empty()).await;
    assert_eq!(h.fake.argvs("grim")[0][2], "DP-1");
}

/// The last two arguments of the only notification.
fn only_note(h: &H) -> Vec<String> {
    let n = h.fake.argvs("notify-send");
    assert_eq!(n.len(), 1, "{n:?}");
    n[0][n[0].len() - 2..].to_vec()
}

#[spectra_core::rt::test(paused)]
async fn monitor_without_focus_notifies() {
    let h = H::new();
    let cfg = cfg_with(h.tmp.path(), vec![After::Clipboard]);
    h.start(cfg, vec![mon("DP-1", false)]).await;
    h.bus.publish(Event::Client(ClientMsg::ScreenshotMonitor));
    until("notified", || !h.fake.argvs("notify-send").is_empty()).await;
    assert_eq!(
        only_note(&h),
        [
            "Screenshot failed",
            "No focused monitor. See the daemon log."
        ]
    );
    assert!(h.fake.argvs("grim").is_empty());
}

#[spectra_core::rt::test(paused)]
async fn monitor_list_failure_notifies() {
    let h = H::new();
    let cfg = cfg_with(h.tmp.path(), vec![After::Clipboard]);
    let m: MonitorsFn = Arc::new(|| Box::pin(async { Err(anyhow::anyhow!("no hyprland")) }));
    h.start_with(cfg, m).await;
    h.bus.publish(Event::Client(ClientMsg::ScreenshotMonitor));
    until("notified", || !h.fake.argvs("notify-send").is_empty()).await;
    assert_eq!(
        only_note(&h),
        [
            "Screenshot failed",
            "Cannot list monitors. See the daemon log."
        ]
    );
}

#[spectra_core::rt::test(paused)]
async fn monitor_grab_failure_notifies_and_leaves_nothing() {
    let h = H::new();
    h.fake.0.fail.lock().unwrap().push("grim".into());
    let cfg = cfg_with(h.tmp.path(), vec![After::Clipboard]);
    h.start(cfg, vec![mon("DP-1", true)]).await;
    h.bus.publish(Event::Client(ClientMsg::ScreenshotMonitor));
    until("notified", || !h.fake.argvs("notify-send").is_empty()).await;
    assert_eq!(
        only_note(&h),
        [
            "Screenshot failed",
            "grim failed for DP-1. See the daemon log."
        ]
    );
    assert!(h.fake.argvs("wl-copy").is_empty());
    assert!(!h.temp.join(format!("monitor-{STAMP}.png")).exists());
}

#[spectra_core::rt::test(paused)]
async fn clipboard_failure_offers_edit_and_save() {
    let h = H::new();
    h.fake.0.fail.lock().unwrap().push("wl-copy".into());
    *h.fake.0.reply.lock().unwrap() = "save".into();
    h.go(vec![After::Clipboard]).await;
    let p = h.temp.join("pick-1-2.png");
    *h.fake.0.notify_watch.lock().unwrap() = Some(p.clone());
    h.shot("pick-1-2.png");
    until("temp removed", || !p.exists()).await;
    let n = h.fake.argvs("notify-send");
    assert_eq!(n.len(), 2, "{n:?}");
    assert!(has(&n[0], &format!("string:image-path:{}", p.display())));
    assert!(has(&n[0], "--action=edit=Edit") && has(&n[0], "--action=save=Save"));
    assert_eq!(
        &n[0][n[0].len() - 2..],
        [
            "Screenshot failed",
            "Copying to the clipboard failed. See the daemon log."
        ]
    );
    // The file was still there to offer, and its Save works.
    assert_eq!(*h.fake.0.notify_saw.lock().unwrap(), [true, true]);
    assert_eq!(n[1][n[1].len() - 2], "Screenshot saved");
    assert_eq!(h.saved(), vec![format!("{STAMP}.png")]);
}

#[spectra_core::rt::test(paused)]
async fn file_failure_offers_edit_and_save() {
    let h = H::new();
    // `[screenshot] dir` can't be created: a file is in the way.
    std::fs::write(&h.dir, b"in the way").unwrap();
    h.go(vec![After::File]).await;
    let p = h.shot("pick-1-2.png");
    until("temp removed", || !p.exists()).await;
    let n = &h.fake.argvs("notify-send")[0];
    assert!(has(n, "--action=edit=Edit") && has(n, "--action=save=Save"));
    assert_eq!(
        &n[n.len() - 2..],
        ["Screenshot failed", "Saving failed. See the daemon log."]
    );
}

#[spectra_core::rt::test(paused)]
async fn clipboard_and_file_failure_name_both() {
    let h = H::new();
    h.fake.0.fail.lock().unwrap().push("wl-copy".into());
    std::fs::write(&h.dir, b"in the way").unwrap();
    h.go(vec![After::Clipboard, After::File]).await;
    let p = h.shot("pick-1-2.png");
    until("temp removed", || !p.exists()).await;
    assert_eq!(
        only_note(&h),
        [
            "Screenshot failed",
            "Copying to the clipboard failed. Saving failed. See the daemon log."
        ]
    );
}

#[spectra_core::rt::test(paused)]
async fn failed_save_action_notifies() {
    let h = H::new();
    *h.fake.0.reply.lock().unwrap() = "save".into();
    std::fs::write(&h.dir, b"in the way").unwrap();
    h.go(vec![After::Clipboard]).await;
    let p = h.shot("pick-1-2.png");
    until("temp removed", || !p.exists()).await;
    let n = h.fake.argvs("notify-send");
    assert_eq!(n.len(), 2, "{n:?}");
    assert_eq!(n[0][n[0].len() - 2], "Screenshot taken");
    assert_eq!(
        n[1][3..],
        ["Screenshot failed", "Saving failed. See the daemon log."]
    );
}

#[spectra_core::rt::test(paused)]
async fn notify_failure_keeps_other_steps() {
    let h = H::new();
    h.fake.0.fail.lock().unwrap().push("notify-send".into());
    h.go(vec![After::Clipboard, After::File]).await;
    let p = h.shot("pick-1-2.png");
    until("temp removed", || !p.exists()).await;
    assert_eq!(h.fake.argvs("wl-copy").len(), 1);
    assert_eq!(h.saved(), vec![format!("{STAMP}.png")]);
}

#[spectra_core::rt::test(paused)]
async fn failed_steps_do_not_stop_the_rest() {
    let h = H::new();
    h.fake.0.fail.lock().unwrap().push("wl-copy".into());
    h.go(vec![After::Clipboard, After::File]).await;
    let p = h.shot("pick-1-2.png");
    until("temp removed", || !p.exists()).await;
    assert_eq!(h.saved(), vec![format!("{STAMP}.png")]);
    // The notification only claims what worked.
    let n = &h.fake.argvs("notify-send")[0];
    assert!(!n.last().unwrap().contains("clipboard"));
}

#[spectra_core::rt::test(paused)]
async fn temp_removed_after_editor_exits() {
    let h = H::new();
    h.fake.0.hang.lock().unwrap().push("swappy".into());
    h.go(vec![After::Editor]).await;
    let p = h.shot("pick-1-2.png");
    until("editor started", || !h.fake.argvs("swappy").is_empty()).await;
    settle().await;
    assert!(p.exists());
    h.fake.0.gate.notify_one();
    until("temp removed", || !p.exists()).await;
}

#[spectra_core::rt::test(paused)]
async fn temp_removed_after_notification_closes() {
    let h = H::new();
    h.fake.0.hang.lock().unwrap().push("notify-send".into());
    h.go(vec![After::Clipboard]).await;
    let p = h.shot("pick-1-2.png");
    until("notified", || !h.fake.argvs("notify-send").is_empty()).await;
    settle().await;
    assert!(p.exists());
    h.fake.0.gate.notify_one();
    until("temp removed", || !p.exists()).await;
}

#[spectra_core::rt::test(paused)]
async fn temp_removed_after_timeout() {
    let h = H::new();
    h.fake.0.hang.lock().unwrap().push("notify-send".into());
    h.go(vec![After::Clipboard]).await;
    let p = h.shot("pick-1-2.png");
    until("notified", || !h.fake.argvs("notify-send").is_empty()).await;
    spectra_core::rt::time::sleep(Duration::from_secs(590)).await;
    assert!(p.exists());
    spectra_core::rt::time::sleep(Duration::from_secs(20)).await;
    until("temp removed", || !p.exists()).await;
}

#[spectra_core::rt::test(paused)]
async fn slow_tool_does_not_block_events() {
    let h = H::new();
    h.fake.0.hang.lock().unwrap().push("wl-copy".into());
    h.go(vec![After::Clipboard]).await;
    h.shot("a.png");
    h.shot("b.png");
    until("both copies started", || h.fake.argvs("wl-copy").len() == 2).await;
}

#[spectra_core::rt::test(paused)]
async fn temp_dir_emptied_at_start_mode_0700() {
    let h = H::new();
    std::fs::create_dir_all(h.temp.join("old-dir")).unwrap();
    std::fs::write(h.temp.join("stale.png"), b"x").unwrap();
    std::fs::set_permissions(&h.temp, std::fs::Permissions::from_mode(0o755)).unwrap();
    let info = h
        .start(cfg_with(h.tmp.path(), vec![After::Clipboard]), vec![])
        .await;
    assert_eq!(
        info,
        CaptureInfo {
            screenshot: true,
            temp_dir: Some(h.temp.to_string_lossy().into_owned())
        }
    );
    let left: Vec<_> = std::fs::read_dir(&h.temp)
        .unwrap()
        .map(|e| e.unwrap().file_name().to_string_lossy().into_owned())
        .collect();
    assert!(!left.contains(&"stale.png".to_string()) && !left.contains(&"old-dir".to_string()));
    let mode = std::fs::metadata(&h.temp).unwrap().permissions().mode() & 0o777;
    assert_eq!(mode, 0o700);
}

#[spectra_core::rt::test(paused)]
async fn swappy_saves_to_dir_and_keeps_user_config() {
    let h = H::new();
    h.go(vec![After::Editor]).await;
    // No generated config: swappy must read the user's own GTK theme.
    assert!(!h.temp.join(".swappy").exists());
    h.shot("pick-1-2.png");
    until("editor", || !h.fake.argvs("swappy").is_empty()).await;
    let calls = h.fake.0.calls.lock().unwrap().clone();
    let env = calls
        .iter()
        .find_map(|c| match c {
            Call::Spawn(_, env) => Some(env.clone()),
            _ => None,
        })
        .unwrap();
    assert_eq!(
        env,
        vec![(
            "XDG_DESKTOP_DIR".to_string(),
            h.dir.to_string_lossy().into_owned()
        )]
    );
}

#[spectra_core::rt::test(paused)]
async fn disabled_publishes_default_and_ignores_events() {
    let h = H::new();
    let mut cfg = cfg_with(h.tmp.path(), vec![After::Clipboard]);
    cfg.enable = false;
    assert_eq!(
        h.start(cfg, vec![mon("DP-1", true)]).await,
        CaptureInfo::default()
    );
    h.bus.publish(Event::Client(ClientMsg::ScreenshotMonitor));
    h.bus.publish(Event::Client(ClientMsg::ScreenshotTaken {
        file: "a.png".into(),
    }));
    settle().await;
    assert_eq!(h.fake.count(), 0);
    assert!(!h.temp.exists());
}

#[spectra_core::rt::test(paused)]
async fn uncreatable_temp_dir_stays_disabled() {
    let h = H::new();
    let blocker = h.tmp.path().join("file");
    std::fs::write(&blocker, b"x").unwrap();
    let mut rx = h.bus.subscribe();
    let m: MonitorsFn = Arc::new(|| Box::pin(async { Ok(vec![mon("DP-1", true)]) }));
    spectra_core::rt::spawn(run_with(
        h.bus.clone(),
        cfg_with(h.tmp.path(), vec![After::Clipboard]),
        Arc::new(h.fake.clone()),
        blocker.join("shots"),
        m,
    ));
    let e = rx.recv().await.unwrap();
    assert_eq!(e.part::<CaptureInfo>(), Some(&CaptureInfo::default()));
    h.bus.publish(Event::Client(ClientMsg::ScreenshotMonitor));
    settle().await;
    assert_eq!(h.fake.count(), 0);
}

#[spectra_core::rt::test(paused)]
async fn stamp_rejects_odd_output() {
    struct Odd;
    impl Tools for Odd {
        fn run(&self, _: Vec<String>) -> BoxFuture<'static, io::Result<String>> {
            Box::pin(async { Ok("tomorrow\n".to_string()) })
        }
        fn run_stdin(&self, _: Vec<String>, _: PathBuf) -> BoxFuture<'static, io::Result<()>> {
            unreachable!()
        }
        fn spawn_wait(
            &self,
            _: Vec<String>,
            _: Vec<(String, String)>,
        ) -> BoxFuture<'static, io::Result<()>> {
            unreachable!()
        }
        fn spawn_app(&self, _: &str, _: Vec<String>) -> BoxFuture<'static, io::Result<()>> {
            unreachable!()
        }
    }
    assert!(names::stamp(&Odd).await.is_err());
    assert_eq!(names::stamp(&Fake::default()).await.unwrap(), STAMP);
}

#[test]
fn reserve_never_reuses_or_truncates() {
    let d = tempfile::tempdir().unwrap();
    std::fs::write(d.path().join("s.png"), b"mine").unwrap();
    let (a, _fa) = names::reserve(d.path(), "s", "png").unwrap();
    let (b, _fb) = names::reserve(d.path(), "s", "png").unwrap();
    assert_eq!(
        (a.clone(), b),
        (d.path().join("s-1.png"), d.path().join("s-2.png"))
    );
    assert_eq!(std::fs::read(d.path().join("s.png")).unwrap(), b"mine");
}

#[spectra_core::rt::test(paused)]
async fn two_saves_in_one_second_keep_both() {
    let h = H::new();
    h.go(vec![After::File]).await;
    let a = h.shot("a.png");
    let b = h.shot("b.png");
    until("temps removed", || !a.exists() && !b.exists()).await;
    assert_eq!(
        h.saved(),
        vec![format!("{STAMP}-1.png"), format!("{STAMP}.png")]
    );
}

#[spectra_core::rt::test(paused)]
async fn double_press_uses_two_temp_files() {
    let h = H::new();
    h.fake.0.hang.lock().unwrap().push("grim".into());
    let cfg = cfg_with(h.tmp.path(), vec![After::Clipboard]);
    h.start(cfg, vec![mon("DP-1", true)]).await;
    h.bus.publish(Event::Client(ClientMsg::ScreenshotMonitor));
    h.bus.publish(Event::Client(ClientMsg::ScreenshotMonitor));
    until("two grabs", || h.fake.argvs("grim").len() == 2).await;
    let g = h.fake.argvs("grim");
    assert_ne!(g[0][3], g[1][3]);
}

// ---- system tools (sh stand-ins only) ----

#[spectra_core::rt::test]
async fn run_stdin_does_not_wait_for_a_background_child() {
    let d = tempfile::tempdir().unwrap();
    let pidfile = d.path().join("pid");
    let input = d.path().join("in");
    std::fs::write(&input, b"x").unwrap();
    let argv = [
        "sh",
        "-c",
        "sleep 30 & echo $! > \"$0\"; exit 0",
        pidfile.to_str().unwrap(),
    ]
    .map(String::from)
    .to_vec();
    let r = spectra_core::rt::time::timeout(
        Duration::from_secs(10),
        crate::system_tools().run_stdin(argv, input),
    )
    .await;
    if let Ok(pid) = std::fs::read_to_string(&pidfile) {
        let _ = std::process::Command::new("kill").arg(pid.trim()).status();
    }
    r.expect("run_stdin hung on the background child").unwrap();
}

#[spectra_core::rt::test]
async fn run_stdin_reports_nonzero_exit() {
    let d = tempfile::tempdir().unwrap();
    let input = d.path().join("in");
    std::fs::write(&input, b"x").unwrap();
    let argv = ["sh", "-c", "exit 3"].map(String::from).to_vec();
    let e = crate::system_tools()
        .run_stdin(argv, input)
        .await
        .unwrap_err();
    assert!(e.to_string().contains("exited with"), "{e}");
}

// ---- recording ----

mod recording {
    use super::*;
    use crate::adapters;
    use crate::record::{file_uri, run_record};
    use crate::recorder::{Exit, RecordJob, Recorder, Recording, Target};
    use spectra_core::rt::sync::watch;

    const FINAL: &str = "recording_20260101_12-00-00.mp4";
    const TEMP: &str = ".recording-20260101120000.mp4";

    struct RecState {
        jobs: Mutex<Vec<RecordJob>>,
        signals: Mutex<Vec<&'static str>>,
        fail_start: Mutex<bool>,
        /// The pid `adopt` accepts.
        adoptable: Mutex<Option<u32>>,
        exit: watch::Sender<Option<Exit>>,
        /// `stop` makes it exit, as a well-behaved recorder does.
        exit_on_stop: Mutex<bool>,
        /// `kill` makes it exit.
        exit_on_kill: Mutex<bool>,
    }

    #[derive(Clone)]
    struct FakeRec(Arc<RecState>);

    struct FakeRecording {
        st: Arc<RecState>,
        pid: u32,
        rx: watch::Receiver<Option<Exit>>,
    }

    fn ok() -> Exit {
        Exit {
            success: true,
            detail: "status 0".into(),
        }
    }

    impl FakeRec {
        fn new() -> Self {
            FakeRec(Arc::new(RecState {
                jobs: Mutex::default(),
                signals: Mutex::default(),
                fail_start: Mutex::new(false),
                adoptable: Mutex::new(None),
                exit: watch::channel(None).0,
                exit_on_stop: Mutex::new(true),
                exit_on_kill: Mutex::new(true),
            }))
        }

        fn recording(&self, pid: u32) -> Box<dyn Recording> {
            self.0.exit.send_replace(None);
            Box::new(FakeRecording {
                st: self.0.clone(),
                pid,
                rx: self.0.exit.subscribe(),
            })
        }
    }

    impl Recorder for FakeRec {
        fn name(&self) -> &'static str {
            "fake-rec"
        }

        fn start(&self, job: RecordJob) -> io::Result<Box<dyn Recording>> {
            if *self.0.fail_start.lock().unwrap() {
                return Err(io::Error::other("fake start failure"));
            }
            self.0.jobs.lock().unwrap().push(job);
            Ok(self.recording(4242))
        }

        fn adopt(&self, pid: u32) -> Option<Box<dyn Recording>> {
            (*self.0.adoptable.lock().unwrap() == Some(pid)).then(|| self.recording(pid))
        }
    }

    impl Recording for FakeRecording {
        fn pid(&self) -> u32 {
            self.pid
        }

        fn stop(&mut self) -> io::Result<()> {
            self.st.signals.lock().unwrap().push("stop");
            if *self.st.exit_on_stop.lock().unwrap() {
                self.st.exit.send_replace(Some(ok()));
            }
            Ok(())
        }

        fn pause(&mut self) -> io::Result<()> {
            self.st.signals.lock().unwrap().push("pause");
            Ok(())
        }

        fn kill(&mut self) -> io::Result<()> {
            self.st.signals.lock().unwrap().push("kill");
            if *self.st.exit_on_kill.lock().unwrap() {
                self.st.exit.send_replace(Some(Exit {
                    success: false,
                    detail: "signal 9".into(),
                }));
            }
            Ok(())
        }

        fn wait(&mut self) -> BoxFuture<'_, Exit> {
            Box::pin(async move {
                let got = self.rx.wait_for(|e| e.is_some()).await;
                got.unwrap().clone().unwrap()
            })
        }
    }

    struct R {
        fake: Fake,
        rec: FakeRec,
        bus: Bus,
        tmp: tempfile::TempDir,
        dir: PathBuf,
        state: PathBuf,
    }

    impl R {
        fn new() -> R {
            let tmp = tempfile::tempdir().unwrap();
            R {
                fake: Fake::default(),
                rec: FakeRec::new(),
                bus: Bus::new(),
                dir: tmp.path().join("videos"),
                state: tmp.path().join("run/spectra/recording.json"),
                tmp,
            }
        }

        fn cfg(&self) -> RecordConfig {
            RecordConfig {
                enable: true,
                recorder: "fake-rec".into(),
                dir: self.dir.clone(),
                extra_args: vec!["--extra".into()],
            }
        }

        fn go(&self, monitors: Vec<CaptureMonitor>) {
            self.go_cfg(self.cfg(), monitors);
        }

        fn go_cfg(&self, cfg: RecordConfig, monitors: Vec<CaptureMonitor>) {
            let m: MonitorsFn = Arc::new(move || {
                let m = monitors.clone();
                Box::pin(async move { Ok(m) })
            });
            spectra_core::rt::spawn(run_record(
                self.bus.clone(),
                cfg,
                Arc::new(self.rec.clone()),
                Arc::new(self.fake.clone()),
                self.state.clone(),
                m,
            ));
        }

        fn press(&self) {
            self.press_with(false, false, false);
        }

        fn press_with(&self, region: bool, sound: bool, clipboard: bool) {
            self.bus.publish(Event::Client(ClientMsg::Record {
                region,
                sound,
                clipboard,
            }));
        }

        fn jobs(&self) -> Vec<RecordJob> {
            self.rec.0.jobs.lock().unwrap().clone()
        }

        fn signals(&self) -> Vec<&'static str> {
            self.rec.0.signals.lock().unwrap().clone()
        }

        async fn started(&self, n: usize) -> RecordJob {
            until("recorder started", || self.jobs().len() == n).await;
            self.jobs().pop().unwrap()
        }

        /// A recording started and with something in its file.
        async fn recording(&self) -> RecordJob {
            let n = self.jobs().len() + 1;
            self.press();
            let job = self.started(n).await;
            std::fs::write(&job.output, b"video").unwrap();
            job
        }

        /// Notifications whose summary is `summary`.
        fn notes(&self, summary: &str) -> Vec<Vec<String>> {
            self.fake
                .argvs("notify-send")
                .into_iter()
                .filter(|a| has(a, summary))
                .collect()
        }

        fn files(&self) -> Vec<String> {
            let mut v: Vec<String> = std::fs::read_dir(&self.dir)
                .map(|d| {
                    d.map(|e| e.unwrap().file_name().to_string_lossy().into_owned())
                        .collect()
                })
                .unwrap_or_default();
            v.sort();
            v
        }

        fn final_file(&self) -> PathBuf {
            self.dir.join(FINAL)
        }

        fn write_state(&self, json: &str) {
            std::fs::create_dir_all(self.state.parent().unwrap()).unwrap();
            std::fs::write(&self.state, json).unwrap();
        }

        /// A state file for `pid` and a temp file holding `content`.
        fn leftover(&self, pid: u32, content: &[u8], clipboard: bool) -> PathBuf {
            std::fs::create_dir_all(&self.dir).unwrap();
            let temp = self.dir.join(TEMP);
            std::fs::write(&temp, content).unwrap();
            let t = temp.to_str().unwrap();
            self.write_state(&format!(
                r#"{{"pid":{pid},"temp":"{t}","clipboard":{clipboard}}}"#
            ));
            temp
        }

        /// Stops the running recording and waits for its notification.
        async fn stop_and_wait(&self) {
            let before = self.notes("Recording stopped").len();
            self.press();
            until("stop notification", || {
                self.notes("Recording stopped").len() > before
            })
            .await;
        }

        async fn start_noted(&self) {
            until("started notification", || {
                !self.notes("Recording started").is_empty()
            })
            .await;
        }
    }

    fn mon_at(name: &str, x: i32, hz: f64, focused: bool) -> CaptureMonitor {
        CaptureMonitor {
            x,
            refresh_hz: hz,
            ..mon(name, focused)
        }
    }

    #[spectra_core::rt::test(paused)]
    async fn toggle_starts_on_focused_monitor_at_its_refresh() {
        let r = R::new();
        r.go(vec![
            mon_at("DP-1", 0, 60.0, false),
            mon_at("DP-2", 1920, 143.98, true),
        ]);
        r.press_with(false, true, false);
        let job = r.started(1).await;
        assert_eq!(
            job.target,
            Target::Monitor {
                name: "DP-2".into(),
                fps: 144
            }
        );
        assert!(job.sound);
        assert_eq!(job.extra_args, ["--extra"]);
        assert_eq!(job.output, r.dir.join(TEMP));
        assert!(job.output.exists(), "the temp name is claimed");
        r.start_noted().await;
        assert_eq!(
            r.notes("Recording started")[0][1..],
            ["-a", "spectra", "-p", "Recording started", "Recording..."]
        );
    }

    #[spectra_core::rt::test(paused)]
    async fn state_file_is_written_before_started_notification() {
        let r = R::new();
        *r.fake.0.notify_watch.lock().unwrap() = Some(r.state.clone());
        r.go(vec![mon("DP-1", true)]);
        let job = r.recording().await;
        r.start_noted().await;
        assert_eq!(*r.fake.0.notify_saw.lock().unwrap(), [true]);
        let v: serde_json::Value =
            serde_json::from_str(&std::fs::read_to_string(&r.state).unwrap()).unwrap();
        assert_eq!(v["pid"], 4242);
        assert_eq!(v["temp"], job.output.to_str().unwrap());
        assert_eq!(v["clipboard"], false);
    }

    #[spectra_core::rt::test(paused)]
    async fn toggle_again_stops_and_moves_file() {
        let r = R::new();
        r.go(vec![mon("DP-1", true)]);
        r.recording().await;
        r.start_noted().await;
        r.stop_and_wait().await;
        assert_eq!(r.signals(), ["stop"]);
        assert_eq!(r.files(), [FINAL]);
        assert_eq!(std::fs::read(r.final_file()).unwrap(), b"video");
        let body = format!("Saved in {}", r.final_file().display());
        assert_eq!(
            r.notes("Recording stopped")[0][1..],
            [
                "-a",
                "spectra",
                "-r",
                "42",
                "--action=watch=Watch",
                "--action=open=Open",
                "--action=delete=Delete",
                "Recording stopped",
                body.as_str()
            ]
        );
    }

    #[spectra_core::rt::test(paused)]
    async fn second_recording_in_the_same_second_keeps_both() {
        let r = R::new();
        r.go(vec![mon("DP-1", true)]);
        r.recording().await;
        r.stop_and_wait().await;
        r.recording().await;
        r.stop_and_wait().await;
        assert_eq!(r.files(), ["recording_20260101_12-00-00-1.mp4", FINAL]);
    }

    #[spectra_core::rt::test(paused)]
    async fn region_uses_max_refresh_of_touched_monitors() {
        let r = R::new();
        *r.fake.0.slurp.lock().unwrap() = "200x100+1900+50\n".into();
        r.go(vec![
            mon_at("DP-1", 0, 59.95, true),
            mon_at("DP-2", 1920, 120.0, false),
            mon_at("DP-3", 3840, 240.0, false),
        ]);
        r.press_with(true, false, false);
        let job = r.started(1).await;
        assert_eq!(
            job.target,
            Target::Region {
                geometry: "200x100+1900+50".into(),
                fps: 120
            }
        );
        assert_eq!(
            r.fake.argvs("slurp"),
            [["slurp", "-f", "%wx%h+%x+%y"].map(String::from).to_vec()]
        );
    }

    #[spectra_core::rt::test(paused)]
    async fn region_cancel_starts_nothing() {
        let r = R::new();
        r.fake.0.fail.lock().unwrap().push("slurp".into());
        r.go(vec![mon("DP-1", true)]);
        r.press_with(true, false, false);
        until("slurp ran", || r.fake.argvs("slurp").len() == 1).await;
        settle().await;
        assert!(r.jobs().is_empty());
        assert!(r.fake.argvs("notify-send").is_empty());
        assert!(r.files().is_empty());
        // And the next press starts fresh.
        r.fake.0.fail.lock().unwrap().clear();
        *r.fake.0.slurp.lock().unwrap() = "10x10+0+0".into();
        r.press_with(true, false, false);
        r.started(1).await;
    }

    #[spectra_core::rt::test(paused)]
    async fn empty_region_cancels() {
        let r = R::new();
        *r.fake.0.slurp.lock().unwrap() = "0x10+5+5\n".into();
        r.go(vec![mon("DP-1", true)]);
        r.press_with(true, false, false);
        until("slurp ran", || r.fake.argvs("slurp").len() == 1).await;
        settle().await;
        assert!(r.jobs().is_empty());
        assert!(r.fake.argvs("notify-send").is_empty());
    }

    #[spectra_core::rt::test(paused)]
    async fn press_during_region_pick_is_ignored() {
        let r = R::new();
        r.fake.0.hang.lock().unwrap().push("slurp".into());
        *r.fake.0.slurp.lock().unwrap() = "10x10+0+0".into();
        r.go(vec![mon("DP-1", true)]);
        r.press_with(true, false, false);
        until("slurp ran", || r.fake.argvs("slurp").len() == 1).await;
        r.press_with(true, false, false);
        r.press();
        settle().await;
        assert_eq!(r.fake.argvs("slurp").len(), 1);
        assert!(r.jobs().is_empty());
        r.fake.0.gate.notify_one();
        r.started(1).await;
        settle().await;
        assert_eq!(r.jobs().len(), 1);
        assert!(r.signals().is_empty());
    }

    #[spectra_core::rt::test(paused)]
    async fn hung_slurp_gives_up_and_the_next_press_starts_fresh() {
        let r = R::new();
        r.fake.0.hang.lock().unwrap().push("slurp".into());
        r.go(vec![mon("DP-1", true)]);
        r.press_with(true, false, false);
        until("slurp ran", || r.fake.argvs("slurp").len() == 1).await;
        spectra_core::rt::time::sleep(Duration::from_secs(601)).await;
        assert!(r.jobs().is_empty());
        r.fake.0.hang.lock().unwrap().clear();
        r.press();
        r.started(1).await;
    }

    #[spectra_core::rt::test(paused)]
    async fn press_while_stopping_is_ignored() {
        let r = R::new();
        *r.rec.0.exit_on_stop.lock().unwrap() = false;
        r.go(vec![mon("DP-1", true)]);
        r.recording().await;
        r.press();
        until("stop sent", || r.signals() == ["stop"]).await;
        r.press();
        r.press_with(true, false, false);
        settle().await;
        assert_eq!(r.signals(), ["stop"]);
        assert_eq!(r.jobs().len(), 1);
        assert!(r.fake.argvs("slurp").is_empty());
        r.rec.0.exit.send_replace(Some(ok()));
        until("file moved", || r.final_file().exists()).await;
    }

    #[spectra_core::rt::test(paused)]
    async fn stopping_recorder_is_killed_after_30_s_and_file_kept() {
        let r = R::new();
        *r.rec.0.exit_on_stop.lock().unwrap() = false;
        r.go(vec![mon("DP-1", true)]);
        r.recording().await;
        r.press();
        until("stop sent", || r.signals() == ["stop"]).await;
        spectra_core::rt::time::sleep(Duration::from_secs(29)).await;
        assert_eq!(r.signals(), ["stop"]);
        spectra_core::rt::time::sleep(Duration::from_secs(2)).await;
        assert_eq!(r.signals(), ["stop", "kill"]);
        until("file moved", || r.final_file().exists()).await;
        assert_eq!(r.files(), [FINAL]);
        assert!(!r.state.exists());
    }

    #[spectra_core::rt::test(paused)]
    async fn recorder_that_survives_kill_is_given_up() {
        let r = R::new();
        *r.rec.0.exit_on_stop.lock().unwrap() = false;
        *r.rec.0.exit_on_kill.lock().unwrap() = false;
        r.go(vec![mon("DP-1", true)]);
        r.recording().await;
        r.press();
        spectra_core::rt::time::sleep(Duration::from_secs(60)).await;
        assert_eq!(r.signals(), ["stop", "kill"]);
        assert_eq!(r.files(), [FINAL]);
        r.recording().await;
        assert_eq!(r.jobs().len(), 2);
    }

    #[spectra_core::rt::test(paused)]
    async fn pause_only_while_recording() {
        let r = R::new();
        *r.rec.0.exit_on_stop.lock().unwrap() = false;
        r.fake.0.hang.lock().unwrap().push("slurp".into());
        *r.fake.0.slurp.lock().unwrap() = "10x10+0+0".into();
        r.go(vec![mon("DP-1", true)]);
        // Idle.
        r.bus.publish(Event::Client(ClientMsg::RecordPause));
        settle().await;
        assert!(r.signals().is_empty());
        // Picking.
        r.press_with(true, false, false);
        until("slurp ran", || r.fake.argvs("slurp").len() == 1).await;
        r.bus.publish(Event::Client(ClientMsg::RecordPause));
        settle().await;
        assert!(r.signals().is_empty());
        // Recording.
        r.fake.0.gate.notify_one();
        r.started(1).await;
        r.bus.publish(Event::Client(ClientMsg::RecordPause));
        until("pause sent", || r.signals() == ["pause"]).await;
        // Stopping.
        r.press();
        until("stop sent", || r.signals() == ["pause", "stop"]).await;
        r.bus.publish(Event::Client(ClientMsg::RecordPause));
        settle().await;
        assert_eq!(r.signals(), ["pause", "stop"]);
    }

    #[spectra_core::rt::test(paused)]
    async fn clipboard_from_start_or_stop_copies_uri() {
        for (at_start, at_stop, copies) in [
            (true, false, true),
            (false, true, true),
            (false, false, false),
        ] {
            let r = R::new();
            r.go(vec![mon("DP-1", true)]);
            r.press_with(false, false, at_start);
            let job = r.started(1).await;
            std::fs::write(&job.output, b"video").unwrap();
            r.press_with(false, false, at_stop);
            until("stop notification", || {
                !r.notes("Recording stopped").is_empty()
            })
            .await;
            settle().await;
            let got = r.fake.argvs("wl-copy");
            if copies {
                assert_eq!(
                    got,
                    [["wl-copy", "--type", "text/uri-list"]
                        .map(String::from)
                        .to_vec()]
                );
                let uri = format!("{}\r\n", file_uri(&r.final_file()));
                assert_eq!(*r.fake.0.stdin_seen.lock().unwrap(), [uri]);
                // The small file for stdin is gone, and wl-copy was never `run`.
                let run_dir = r.state.parent().unwrap();
                let left: Vec<_> = std::fs::read_dir(run_dir).unwrap().collect();
                assert!(left.is_empty(), "{left:?}");
                let calls = r.fake.0.calls.lock().unwrap().clone();
                assert!(calls.iter().any(|c| matches!(c, Call::Stdin(..))));
                assert!(
                    !calls
                        .iter()
                        .any(|c| matches!(c, Call::Run(a) if a[0] == "wl-copy"))
                );
            } else {
                assert!(got.is_empty());
            }
        }
    }

    #[test]
    fn uri_is_percent_encoded() {
        assert_eq!(
            file_uri(Path::new("/home/me/my vids#1/ä%_-.~.mp4")),
            "file:///home/me/my%20vids%231/%C3%A4%25_-.~.mp4"
        );
    }

    #[spectra_core::rt::test(paused)]
    async fn failed_start_notifies_and_resets() {
        let r = R::new();
        *r.rec.0.fail_start.lock().unwrap() = true;
        r.go(vec![mon("DP-1", true)]);
        r.press();
        until("failure notification", || {
            !r.notes("Recording failed").is_empty()
        })
        .await;
        let n = &r.notes("Recording failed")[0];
        assert!(
            n.last().unwrap().contains("fake-rec")
                && n.last().unwrap().ends_with("See the daemon log."),
            "{n:?}"
        );
        assert!(r.files().is_empty(), "no empty file left");
        assert!(!r.state.exists());
        *r.rec.0.fail_start.lock().unwrap() = false;
        r.press();
        r.started(1).await;
    }

    #[spectra_core::rt::test(paused)]
    async fn early_exit_removes_empty_file() {
        let r = R::new();
        r.go(vec![mon("DP-1", true)]);
        r.press();
        let job = r.started(1).await;
        until("state file", || r.state.exists()).await;
        r.start_noted().await;
        r.rec.0.exit.send_replace(Some(Exit {
            success: false,
            detail: "status 1".into(),
        }));
        until("failure notification", || {
            !r.notes("Recording failed").is_empty()
        })
        .await;
        assert!(!job.output.exists());
        assert!(r.files().is_empty());
        assert!(!r.state.exists());
        assert_eq!(
            r.notes("Recording failed")[0][1..],
            [
                "-a",
                "spectra",
                "-r",
                "42",
                "Recording failed",
                "fake-rec exited with status 1. See the daemon log."
            ]
        );
        // A press now starts fresh rather than stopping a dead recorder.
        r.press();
        r.started(2).await;
        assert!(r.signals().is_empty());
    }

    #[spectra_core::rt::test(paused)]
    async fn unexpected_exit_keeps_file() {
        let r = R::new();
        r.go(vec![mon("DP-1", true)]);
        r.recording().await;
        r.rec.0.exit.send_replace(Some(Exit {
            success: false,
            detail: "signal 11".into(),
        }));
        until("stop notification", || {
            !r.notes("Recording stopped").is_empty()
        })
        .await;
        assert_eq!(r.files(), [FINAL]);
        assert!(r.notes("Recording failed").is_empty());
        assert!(!r.state.exists());
    }

    #[spectra_core::rt::test(paused)]
    async fn delete_action_removes_file() {
        let r = R::new();
        *r.fake.0.reply.lock().unwrap() = "delete".into();
        r.go(vec![mon("DP-1", true)]);
        r.recording().await;
        r.stop_and_wait().await;
        until("file deleted", || !r.final_file().exists()).await;
        assert!(r.fake.argvs("xdg-open").is_empty());
    }

    #[spectra_core::rt::test(paused)]
    async fn watch_and_open_actions_use_xdg_open() {
        for (reply, target_is_file) in [("watch", true), ("open", false)] {
            let r = R::new();
            *r.fake.0.reply.lock().unwrap() = reply.into();
            r.go(vec![mon("DP-1", true)]);
            r.recording().await;
            r.stop_and_wait().await;
            until("xdg-open", || r.fake.argvs("xdg-open").len() == 1).await;
            let want = if target_is_file {
                r.final_file()
            } else {
                r.dir.clone()
            };
            // An app in its own scope, like the launcher's.
            assert!(r.fake.0.calls.lock().unwrap().contains(&Call::App(
                "xdg-open".into(),
                vec!["xdg-open".into(), want.to_string_lossy().into_owned()],
            )));
            assert!(r.final_file().exists());
        }
    }

    #[spectra_core::rt::test(paused)]
    async fn hung_or_failed_notifications_change_nothing() {
        for prog_fails in [false, true] {
            let r = R::new();
            let list = if prog_fails {
                &r.fake.0.fail
            } else {
                &r.fake.0.hang
            };
            list.lock().unwrap().push("notify-send".into());
            r.go(vec![mon("DP-1", true)]);
            r.recording().await;
            r.press();
            until("file moved", || r.final_file().exists()).await;
            assert!(!r.state.exists());
            r.recording().await;
            assert_eq!(r.jobs().len(), 2);
        }
    }

    #[spectra_core::rt::test(paused)]
    async fn stop_notification_waits_only_briefly_for_the_start_id() {
        let r = R::new();
        r.fake.0.hang.lock().unwrap().push("notify-send".into());
        r.go(vec![mon("DP-1", true)]);
        r.recording().await;
        r.press();
        spectra_core::rt::time::sleep(Duration::from_secs(10)).await;
        let n = r.notes("Recording stopped");
        assert_eq!(n.len(), 1);
        assert!(!has(&n[0], "-r"), "{n:?}");
    }

    #[spectra_core::rt::test(paused)]
    async fn adopts_live_recorder() {
        let r = R::new();
        *r.rec.0.adoptable.lock().unwrap() = Some(777);
        r.leftover(777, b"video", true);
        r.go(vec![mon("DP-1", true)]);
        settle().await;
        assert!(r.state.exists());
        assert!(r.notes("Recording recovered").is_empty());
        r.bus.publish(Event::Client(ClientMsg::RecordPause));
        until("pause sent", || r.signals() == ["pause"]).await;
        r.press();
        until("stop notification", || {
            !r.notes("Recording stopped").is_empty()
        })
        .await;
        assert_eq!(r.signals(), ["pause", "stop"]);
        assert!(r.jobs().is_empty(), "no second recorder");
        assert_eq!(r.files(), [FINAL]);
        assert!(!r.state.exists());
        assert!(!has(&r.notes("Recording stopped")[0], "-r"));
        // The clipboard flag came through the state file.
        until("copied", || r.fake.argvs("wl-copy").len() == 1).await;
    }

    #[spectra_core::rt::test(paused)]
    async fn recovers_dead_recorder_file() {
        let r = R::new();
        r.leftover(999, b"video", false);
        r.go(vec![mon("DP-1", true)]);
        until("recovery notification", || {
            !r.notes("Recording recovered").is_empty()
        })
        .await;
        assert_eq!(r.files(), [FINAL]);
        assert!(!r.state.exists());
        let body = format!(
            "Saved in {}. It may be cut off at the end.",
            r.final_file().display()
        );
        assert_eq!(
            r.notes("Recording recovered")[0][1..],
            ["-a", "spectra", "Recording recovered", body.as_str()]
        );
        r.press();
        r.started(1).await;
    }

    #[spectra_core::rt::test(paused)]
    async fn failed_recovery_notifies_with_the_temp_path() {
        use std::os::unix::fs::PermissionsExt;
        let r = R::new();
        let temp = r.leftover(999, b"video", false);
        // Nothing can be created beside the temp file, so the move fails.
        std::fs::set_permissions(&r.dir, std::fs::Permissions::from_mode(0o555)).unwrap();
        r.go(vec![mon("DP-1", true)]);
        until("failure notification", || {
            !r.notes("Recording failed").is_empty()
        })
        .await;
        std::fs::set_permissions(&r.dir, std::fs::Permissions::from_mode(0o755)).unwrap();
        let body = format!(
            "Cannot rename the file; it stays at {}. See the daemon log.",
            temp.display()
        );
        assert_eq!(
            r.notes("Recording failed")[0][1..],
            ["-a", "spectra", "Recording failed", body.as_str()]
        );
        assert!(r.notes("Recording recovered").is_empty());
        assert!(temp.exists());
        assert!(!r.state.exists());
    }

    #[spectra_core::rt::test(paused)]
    async fn dead_recorder_with_empty_file_leaves_nothing() {
        let r = R::new();
        r.leftover(999, b"", false);
        r.go(vec![mon("DP-1", true)]);
        settle().await;
        assert!(r.files().is_empty());
        assert!(!r.state.exists());
        assert!(r.fake.argvs("notify-send").is_empty());
    }

    #[spectra_core::rt::test(paused)]
    async fn corrupt_state_file_is_ignored() {
        let r = R::new();
        r.write_state("{not json");
        r.go(vec![mon("DP-1", true)]);
        r.press();
        r.started(1).await;
        assert!(r.notes("Recording recovered").is_empty());
        until("new state file", || {
            std::fs::read_to_string(&r.state).is_ok_and(|s| s.contains("4242"))
        })
        .await;
    }

    #[spectra_core::rt::test(paused)]
    async fn state_file_cannot_name_a_foreign_file() {
        let r = R::new();
        let other = r.tmp.path().join("precious.mp4");
        std::fs::write(&other, b"mine").unwrap();
        let t = other.to_str().unwrap();
        r.write_state(&format!(r#"{{"pid":999,"temp":"{t}","clipboard":false}}"#));
        r.go(vec![mon("DP-1", true)]);
        settle().await;
        assert_eq!(std::fs::read(&other).unwrap(), b"mine");
        assert!(!r.state.exists());
        assert!(r.fake.argvs("notify-send").is_empty());
    }

    #[spectra_core::rt::test(paused)]
    async fn state_file_removed_after_stop() {
        let r = R::new();
        r.go(vec![mon("DP-1", true)]);
        r.recording().await;
        until("state file", || r.state.exists()).await;
        r.stop_and_wait().await;
        assert!(!r.state.exists());
    }

    #[spectra_core::rt::test(paused)]
    async fn no_focused_monitor_notifies_failure() {
        let r = R::new();
        r.go(vec![mon("DP-1", false)]);
        r.press();
        until("failure notification", || {
            !r.notes("Recording failed").is_empty()
        })
        .await;
        assert!(r.jobs().is_empty());
        assert!(r.files().is_empty());
        r.bus.publish(Event::Client(ClientMsg::RecordPause));
        settle().await;
        assert!(r.signals().is_empty());
    }

    #[spectra_core::rt::test(paused)]
    async fn disabled_ignores_events() {
        let r = R::new();
        r.leftover(999, b"video", false);
        let cfg = RecordConfig {
            enable: false,
            ..r.cfg()
        };
        r.go_cfg(cfg, vec![mon("DP-1", true)]);
        r.press();
        r.bus.publish(Event::Client(ClientMsg::RecordPause));
        settle().await;
        assert!(r.jobs().is_empty() && r.signals().is_empty());
        assert_eq!(r.fake.count(), 0);
        assert!(r.state.exists(), "left for a daemon that has it enabled");
    }

    /// Kills the stand-in by pid if the test ends early.
    struct KillPid(u32);

    impl Drop for KillPid {
        fn drop(&mut self) {
            let _ = std::process::Command::new("kill")
                .args(["-KILL", &self.0.to_string()])
                .status();
        }
    }

    /// The real adapter and an `sh` stand-in, across a daemon restart.
    #[spectra_core::rt::test]
    async fn recording_survives_a_daemon_restart() {
        let r = R::new();
        let script = r.tmp.path().join(adapters::NAMES[0]);
        let body = "#!/bin/sh\nfor a; do out=$a; done\necho video > \"$out\"\n\
                    trap 'exit 0' INT\nwhile :; do sleep 0.05; done\n";
        std::fs::write(&script, body).unwrap();
        std::fs::set_permissions(&script, std::fs::Permissions::from_mode(0o755)).unwrap();
        // Lets any fork in another test drop its copy of the write descriptor.
        spectra_core::rt::time::sleep(Duration::from_millis(50)).await;
        let run = || {
            let m: MonitorsFn = Arc::new(|| Box::pin(async { Ok(vec![mon("DP-1", true)]) }));
            spectra_core::rt::spawn(run_record(
                r.bus.clone(),
                r.cfg(),
                Arc::new(crate::adapters::gpu_screen_recorder::Gsr::with_program(
                    &script,
                )),
                Arc::new(r.fake.clone()),
                r.state.clone(),
                m,
            ))
        };
        let first = run();
        spectra_core::rt::yield_now().await;
        r.press();
        let temp = r.dir.join(TEMP);
        until("recorder wrote", || {
            r.state.exists() && std::fs::read(&temp).is_ok_and(|c| !c.is_empty())
        })
        .await;
        let v: serde_json::Value =
            serde_json::from_str(&std::fs::read_to_string(&r.state).unwrap()).unwrap();
        let pid = v["pid"].as_u64().unwrap() as u32;
        let _cleanup = KillPid(pid);
        first.abort();
        let _ = first.await;
        let alive = || std::path::Path::new(&format!("/proc/{pid}")).exists();
        assert!(alive(), "a daemon stop must not stop the recording");

        let _second = run();
        spectra_core::rt::yield_now().await;
        settle().await;
        assert!(r.notes("Recording recovered").is_empty());
        r.press();
        until("file moved", || r.final_file().exists()).await;
        assert_eq!(r.files(), [FINAL]);
        assert!(!r.state.exists());
    }

    #[test]
    fn adapters_names_is_the_config_list() {
        assert_eq!(adapters::NAMES, RECORDERS);
    }
}
