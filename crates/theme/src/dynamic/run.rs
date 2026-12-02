//! Follows the wallpapers and publishes their scheme. Every wallpaper is
//! analysed ahead, from its thumbnail, on the blocking pool (its seed and
//! its quantized colours), so a change or a preview is answered at once from
//! the caches (merging several and building the scheme takes about a
//! millisecond, inline, no debounce); the state the shell gets then carries
//! the new theme a few ms after the new wallpaper, and the shell starts the
//! colour change on the picture's first frame (`ThemeInfo.source`). Only a
//! picture never analysed is decoded on demand. With `follow_preview`, the
//! picker's preview drives it too; its end goes back to the applied
//! pictures. A preview is never remembered: theme.json holds it only while
//! it is live.

use std::collections::HashSet;
use std::path::{Path, PathBuf};

use spectra_core::bus::{Bus, Event};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::JoinHandle;
use spectra_core::rt::sync::broadcast::{Receiver, error::RecvError};

use super::analyse::Analysis;
use super::cache::Cache;
use super::combine::combine;
use super::follow::{Follow, Shown};
use super::gather::{Gathered, Job, gather, needs_hist, source_of};
use super::hist::{Histogram, Store};
use super::{analyse_file, debug, picture_key};
use crate::{ModeChoice, ThemeConfig};

/// Pictures analysed per background batch (one blocking job at a time).
pub const BATCH: usize = 8;

type Done = Vec<(String, String, anyhow::Result<(Analysis, Histogram)>)>;

/// Pictures of the list with no analysis (or, when several are merged, no
/// histogram) yet, as (picture, key, what to decode): the thumbnail once
/// made; with no thumbnail cache the picture; none while its thumbnail is
/// being made (the list comes again then).
fn missing(
    f: &Follow,
    list: &[(String, Option<String>)],
    cache: &Cache,
    hists: &Store,
) -> Vec<Job> {
    let need_hist = needs_hist(f.how, 2) || f.any_all();
    list.iter()
        .filter_map(|(p, thumb)| {
            let decode = match thumb.as_deref() {
                Some("") => return None,
                Some(t) => t.to_string(),
                None => f.source_for(p),
            };
            let key = picture_key(p)?;
            let have = cache.get(&key).is_some() && (!need_hist || hists.has(&key));
            (!have).then(|| (p.clone(), key, decode))
        })
        .collect()
}

fn spawn_batch(batch: Vec<Job>) -> JoinHandle<Done> {
    spectra_core::rt::spawn_blocking(move || {
        batch
            .into_iter()
            .map(|(p, k, d)| {
                let r = analyse_file(Path::new(&d));
                (p, k, r)
            })
            .collect()
    })
}

/// Keeps one decoded picture in both caches (the analysis file is saved by
/// the caller).
fn keep(cache: &mut Cache, hists: &Store, key: String, a: Analysis, h: &Histogram) {
    hists.put(&key, h);
    for gone in cache.put(key, a) {
        hists.remove(&gone);
    }
}

/// `rx` subscribed before the module starts, so no wallpaper is missed.
pub async fn follow_wallpaper(
    bus: Bus,
    mut rx: Receiver<Event>,
    mut cfg: ThemeConfig,
    cache_file: Option<PathBuf>,
    hold_paths: Vec<String>,
) {
    let base_mode = cfg.mode;
    let mut f = Follow::new(&cfg.monitor, hold_paths);
    f.how = cfg.wallpapers;
    f.weight = cfg.weight;
    let hists = Store::beside(cache_file.as_deref());
    let mut cache = Cache::open(cache_file);
    // The pictures whose colours are live (and whether as the preview);
    // ones that failed to decode.
    let mut shown: Option<(Vec<Shown>, bool)> = None;
    let mut failed: HashSet<String> = HashSet::new();
    // The pictures still to analyse ahead.
    let mut todo: Vec<Job> = Vec::new();
    // The background batch, and an on-demand decode for the wanted pictures.
    let mut ahead: Option<JoinHandle<Done>> = None;
    let mut urgent: Option<JoinHandle<Done>> = None;
    loop {
        // Apply whatever is wanted now, from the caches when they can.
        // A pick of the previewed picture changes only the preview flag,
        // which still has to reach theme.json.
        let previewing = f.previewing();
        if urgent.is_none()
            && let Some(set) = f.desired().filter(|s| {
                shown
                    .as_ref()
                    .is_none_or(|(was, p)| was != s || *p != previewing)
            })
        {
            match gather(&set, &f, &cache, &hists, &mut failed) {
                Gathered::Ready(parts) => {
                    let t0 = std::time::Instant::now();
                    if let Some(a) = combine(&parts, f.how()) {
                        let n = parts.len();
                        debug::log(|| format!("{n} pictures combined in {:?}", t0.elapsed()));
                        let before = shown.as_ref().map(|(s, _)| s.as_slice());
                        publish(&bus, &cfg, &a, &source_of(&set, before), previewing);
                    }
                    shown = Some((set, previewing));
                }
                Gathered::Decode(jobs) => {
                    debug::log(|| format!("{} pictures not analysed yet, decoding", jobs.len()));
                    urgent = Some(spawn_batch(jobs));
                }
            }
        }
        if ahead.is_none() && !todo.is_empty() {
            let n = todo.len().min(BATCH);
            ahead = Some(spawn_batch(todo.drain(..n).collect()));
        }
        let ahead_done = async {
            match ahead.as_mut() {
                Some(h) => h.await,
                None => std::future::pending().await,
            }
        };
        let urgent_done = async {
            match urgent.as_mut() {
                Some(h) => h.await,
                None => std::future::pending().await,
            }
        };
        spectra_core::select! {
            r = urgent_done => {
                urgent = None;
                for (p, k, r) in r.unwrap_or_default() {
                    match r {
                        Ok((a, h)) => keep(&mut cache, &hists, k, a, &h),
                        Err(e) => {
                            eprintln!("theme: {p}: {e:#}; leaving it out");
                            failed.insert(p);
                        }
                    }
                }
                cache.save();
            }
            r = ahead_done => {
                ahead = None;
                let done = r.unwrap_or_default();
                let n = done.len();
                for (p, k, r) in done {
                    match r {
                        Ok((a, h)) => keep(&mut cache, &hists, k, a, &h),
                        Err(e) => debug::log(|| format!("{p}: not analysed ahead: {e:#}")),
                    }
                }
                if todo.is_empty() || n > 0 {
                    cache.save();
                }
                if todo.is_empty() {
                    debug::log(|| "every wallpaper analysed".into());
                }
            }
            ev = rx.recv() => { match ev {
                Ok(Event::Slice(s)) if s.get::<spectra_core::model::WallpaperMap>().is_some() => {
                    f.map = s.get::<spectra_core::model::WallpaperMap>().unwrap().clone();
                    debug::log(|| format!("wallpaper event, wants {:?}", f.desired()));
                }
                Ok(Event::WallpaperListChanged(l)) => {
                    f.set_list(&l);
                    // The pictures may have changed on disk: try them again.
                    failed.clear();
                    let list: Vec<_> = l.items.iter().map(|i| (i.path.clone(), i.thumb.clone())).collect();
                    todo = missing(&f, &list, &cache, &hists);
                }
                Ok(Event::WindowsChanged(s)) => {
                    if s.monitors != f.monitors {
                        f.monitors = s.monitors.clone();
                    }
                }
                Ok(Event::RolesChanged(r)) => f.roles = r,
                Ok(Event::Settings { feature, values }) if feature == "theme" => {
                    f.hold = spectra_core::reactions::get(&values, "hold", false);
                    // `theme.mode` (136): a mode's light/dark over `[theme] mode`.
                    let mode = spectra_core::reactions::get::<Option<ModeChoice>>(&values, "mode", None).unwrap_or(base_mode);
                    if mode != cfg.mode {
                        cfg.mode = mode;
                        shown = None;
                        debug::log(|| format!("mode {mode:?} from the settings"));
                    }
                }
                Ok(Event::Client(ClientMsg::WallpaperPreview { path, monitor })) if cfg.follow_preview => {
                    f.set_preview(path, monitor.as_deref());
                    debug::log(|| format!("preview event, wants {:?}", f.desired()));
                }
                Ok(Event::Client(ClientMsg::WallpaperPreviewSet { name, paths })) if cfg.follow_preview => {
                    f.set_preview_set(name.as_deref(), paths);
                    debug::log(|| format!("set preview event, wants {:?}", f.desired()));
                }
                Ok(_) | Err(RecvError::Lagged(_)) => {}
                Err(RecvError::Closed) => return,
            } }
        }
    }
}

fn publish(bus: &Bus, cfg: &ThemeConfig, a: &Analysis, picture: &str, preview: bool) {
    let mut t = super::scheme(a, cfg);
    t.source = Some(picture.to_string());
    t.preview = preview;
    bus.publish(Event::slice(t));
    debug::log(|| format!("scheme published for {picture}"));
}
