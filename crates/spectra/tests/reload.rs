//! Config hot reload: the real watcher, loader and reload loop with the
//! theme module (publishes `look`), over the real socket.

use std::path::Path;
use std::time::Duration;

use spectra::config::{self, Config};
use spectra::daemon::{self, Reload, Task};
use spectra::server::bind;
use spectra_core::bus::Bus;
use spectra_core::rt::io::{AsyncBufReadExt, BufReader, NextLine};
use spectra_core::rt::net::UnixStream;

type Reader = spectra_core::rt::io::Lines<BufReader<spectra_core::rt::net::UnixStream>>;

fn modules(bus: Bus, cfg: Config) -> daemon::Started {
    Box::pin(async move {
        let t: Task = Box::pin(spectra_theme::run(
            bus,
            cfg.theme,
            cfg.look,
            spectra_theme::Files::default(),
        ));
        Ok(vec![t])
    })
}

/// Replaces the file the way most editors do: a new file renamed over it.
fn write(p: &Path, text: &str) {
    let tmp = p.with_extension("tmp");
    std::fs::write(&tmp, text).unwrap();
    std::fs::rename(&tmp, p).unwrap();
}

/// Reads until a state line satisfies `ok`; returns it and whether a hello
/// came first.
async fn state_where(
    r: &mut Reader,
    ok: impl Fn(&serde_json::Value) -> bool,
) -> (serde_json::Value, bool) {
    let mut hello = false;
    spectra_core::rt::time::timeout(Duration::from_secs(5), async {
        loop {
            let l = r.next_line().await.unwrap().expect("eof");
            let v: serde_json::Value = serde_json::from_str(&l).unwrap();
            if v["type"] == "hello" {
                hello = true;
            }
            if v["type"] == "state" && ok(&v) {
                return v;
            }
        }
    })
    .await
    .map(|v| (v, hello))
    .expect("no matching state")
}

#[spectra_core::rt::test]
async fn reload_applies_valid_config_and_keeps_old_on_invalid() {
    let dir = tempfile::tempdir().unwrap();
    let cfg_path = dir.path().join("config.toml");
    write(&cfg_path, "[look]\nstyle = \"filled\"\n");
    let sock = dir.path().join("s.sock");
    let listener = bind(&sock).unwrap();
    let bus = Bus::new();
    let tasks = modules(bus.clone(), config::load_from(&cfg_path).unwrap())
        .await
        .unwrap();
    let ms = Duration::from_millis;
    let reload = Reload {
        config: cfg_path.clone(),
        start: Box::new(modules),
        interval: ms(50),
        quiet: ms(100),
    };
    let run = daemon::run_reloading(
        &sock,
        listener,
        bus,
        tasks,
        Some(reload),
        std::future::pending(),
    );
    let client = async {
        let s = UnixStream::connect(&sock).await.unwrap();
        let (r, _w) = (s.clone(), s);
        let mut r = BufReader::new(r).lines();
        state_where(&mut r, |v| v["look"]["style"] == "filled").await;

        write(&cfg_path, "[look]\nstyle = \"flat\"\n");
        let (v, hello) = state_where(&mut r, |v| v["look"]["style"] == "flat").await;
        assert!(hello, "a reload sends hello again");
        assert_eq!(v["config_error"], serde_json::Value::Null);

        write(&cfg_path, "[look]\nstyle = \"neon\"\n");
        let (v, _) = state_where(&mut r, |v| !v["config_error"].is_null()).await;
        let e = v["config_error"].as_str().unwrap();
        assert!(e.contains("config.toml"), "{e}");
        assert_eq!(v["look"]["style"], "flat", "the running config stays");

        // Back to the running config: the error clears.
        write(&cfg_path, "[look]\nstyle = \"flat\"\n");
        let (v, _) = state_where(&mut r, |v| v["config_error"].is_null()).await;
        assert_eq!(v["look"]["style"], "flat");

        write(&cfg_path, "[look\n");
        state_where(&mut r, |v| !v["config_error"].is_null()).await;
        // A symlink re-pointed to another file (home-manager): a valid config
        // clears the error with the reload.
        let other = dir.path().join("other.toml");
        std::fs::write(&other, "[look]\nstyle = \"outlined\"\n").unwrap();
        let tmp = dir.path().join("link.tmp");
        std::os::unix::fs::symlink(&other, &tmp).unwrap();
        std::fs::rename(&tmp, &cfg_path).unwrap();
        let (v, _) = state_where(&mut r, |v| v["look"]["style"] == "outlined").await;
        assert_eq!(v["config_error"], serde_json::Value::Null);
    };
    spectra_core::select! {
        r = run => panic!("daemon ended: {r:?}"),
        () = client => {}
    }
}

/// Only the reactions engine, from the full feature list of `cfg`.
fn rules_only(bus: Bus, cfg: Config) -> daemon::Started {
    Box::pin(async move {
        let ctx = spectra_core::feature::Ctx {
            bus,
            dirs: Default::default(),
            first: true,
        };
        let mut out = Vec::new();
        for f in spectra::features::list(cfg)? {
            if f.name() == "rules" {
                out.extend(f.start(&ctx)?);
            }
        }
        Ok(out)
    })
}

/// A saved `rules.d` file applies at once (127, you): no rebuild.
#[spectra_core::rt::test]
async fn a_saved_rules_file_applies_live() {
    use spectra_core::rt::io::AsyncWriteExt;
    let dir = tempfile::tempdir().unwrap();
    let cfg_path = dir.path().join("config.toml");
    write(&cfg_path, "[idle]\nmode = \"off\"\n");
    std::fs::create_dir(dir.path().join("rules.d")).unwrap();
    let sock = dir.path().join("s.sock");
    let listener = bind(&sock).unwrap();
    let bus = Bus::new();
    let tasks = rules_only(bus.clone(), config::load_from(&cfg_path).unwrap())
        .await
        .unwrap();
    let ms = Duration::from_millis;
    let reload = Reload {
        config: cfg_path.clone(),
        start: Box::new(rules_only),
        interval: ms(50),
        quiet: ms(100),
    };
    let run = daemon::run_reloading(
        &sock,
        listener,
        bus,
        tasks,
        Some(reload),
        std::future::pending(),
    );
    let client = async {
        let s = UnixStream::connect(&sock).await.unwrap();
        let (r, mut w) = (s.clone(), s);
        let mut r = BufReader::new(r).lines();
        state_where(&mut r, |_| true).await;
        write(
            &dir.path().join("rules.d/focus.toml"),
            "[modes.focus]\nlabel = \"Focus\"\n",
        );
        let (_, hello) = state_where(&mut r, |_| true).await;
        assert!(hello, "the saved file reloads");
        let on = "{\"type\":\"mode\",\"mode\":\"focus\",\"setting\":\"on\"}\n";
        w.write_all(on.as_bytes()).await.unwrap();
        state_where(&mut r, |v| v["modes"] == serde_json::json!(["focus"])).await;
    };
    spectra_core::select! {
        r = run => panic!("daemon ended: {r:?}"),
        () = client => {}
    }
}
