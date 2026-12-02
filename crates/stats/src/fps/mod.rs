//! The game's frame rate from MangoHud's CSV log, read every 250 ms
//! while game mode is on. Without MangoHud (no log, or none written for
//! `STALE`) there is no FPS: the shell leaves the FPS section out.

pub mod csv;
pub mod pick;
pub mod tail;

use std::collections::VecDeque;
use std::path::PathBuf;
use std::time::{Duration, SystemTime};

use spectra_core::model::Fps;
use spectra_core::rt::time::Instant;

use csv::Row;

/// No new row for this long: no FPS.
const STALE: Duration = Duration::from_secs(2);
/// The graph's span (one bucket per second).
pub const GRAPH_S: u64 = 120;
/// 1% low over this span, from this many rows on.
const LOW_SPAN: Duration = Duration::from_secs(60);
const LOW_MIN_ROWS: usize = 50;
/// Old logs are looked for at most this often.
const CLEAN_EVERY: Duration = Duration::from_secs(60);

pub struct Reader {
    tail: tail::Tail,
    rows: VecDeque<(Instant, Row)>,
    cleaned: Option<Instant>,
}

impl Reader {
    /// `dir` is MangoHud's `output_folder`; created when missing.
    pub fn new(dir: PathBuf) -> Reader {
        let _ = std::fs::create_dir_all(&dir);
        Reader {
            tail: tail::Tail::new(dir),
            rows: VecDeque::new(),
            cleaned: None,
        }
    }

    /// Reads what is new and returns the FPS now.
    pub fn poll(&mut self, now: Instant) -> Option<Fps> {
        for r in self.tail.poll() {
            self.rows.push_back((now, r));
        }
        if self
            .cleaned
            .is_none_or(|t| now.saturating_duration_since(t) >= CLEAN_EVERY)
        {
            self.cleaned = Some(now);
            self.tail.clean(SystemTime::now());
        }
        let span = Duration::from_secs(GRAPH_S);
        while self
            .rows
            .front()
            .is_some_and(|(t, _)| now.saturating_duration_since(*t) >= span)
        {
            self.rows.pop_front();
        }
        summary(&self.rows, now)
    }

    /// A new session: no rows from the last one; `pid` is its game's
    /// process, whose log is followed when it has one open.
    pub fn clear(&mut self, pid: Option<u32>) {
        self.rows.clear();
        self.tail.set_pid(pid);
    }
}

fn summary(rows: &VecDeque<(Instant, Row)>, now: Instant) -> Option<Fps> {
    let (at, last) = rows.back()?;
    if now.saturating_duration_since(*at) >= STALE {
        return None;
    }
    let mut graph: Vec<Option<f32>> = vec![None; GRAPH_S as usize];
    let mut recent: Vec<f32> = vec![];
    let mut max_ms: f32 = 0.0;
    for (t, r) in rows {
        let age = now.saturating_duration_since(*t);
        let i = GRAPH_S as usize - 1 - (age.as_secs() as usize).min(GRAPH_S as usize - 1);
        graph[i] = Some(graph[i].map_or(r.frametime_ms, |m| m.max(r.frametime_ms)));
        max_ms = max_ms.max(r.frametime_ms);
        if age < LOW_SPAN {
            recent.push(r.frametime_ms);
        }
    }
    Some(Fps {
        fps: last.fps,
        frametime_ms: last.frametime_ms,
        low1: low1(&mut recent),
        max_ms,
        graph,
    })
}

/// 1% low: the fps of the 99th percentile frame time.
fn low1(frametimes: &mut [f32]) -> Option<f32> {
    if frametimes.len() < LOW_MIN_ROWS {
        return None;
    }
    frametimes.sort_by(|a, b| a.total_cmp(b));
    let i = ((frametimes.len() as f32 * 0.99) as usize).min(frametimes.len() - 1);
    let ms = frametimes[i];
    (ms > 0.0).then(|| 1000.0 / ms)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;

    fn append(p: &std::path::Path, s: &str) {
        let mut f = std::fs::OpenOptions::new()
            .create(true)
            .append(true)
            .open(p)
            .unwrap();
        f.write_all(s.as_bytes()).unwrap();
    }

    #[spectra_core::rt::test(paused)]
    async fn fps_from_a_fake_log_then_stale() {
        let d = tempfile::tempdir().unwrap();
        let log = d.path().join("mangohud").join("Game_2026.csv");
        let mut r = Reader::new(d.path().join("mangohud"));
        let t0 = Instant::now();
        assert_eq!(r.poll(t0), None);
        append(&log, "fps,frametime\n");
        assert_eq!(r.poll(t0), None); // opened at its end
        // 60 s of rows, 10 per second: 6.9 ms with one 40 ms spike.
        for s in 0..60u64 {
            let mut rows = String::new();
            for i in 0..10 {
                let ft = if s == 30 && i == 0 { 40.0 } else { 6.9 };
                rows.push_str(&format!("144,{ft}\n"));
            }
            append(&log, &rows);
            r.poll(t0 + Duration::from_secs(s));
        }
        let now = t0 + Duration::from_secs(59);
        let f = r.poll(now).unwrap();
        assert_eq!((f.fps, f.frametime_ms, f.max_ms), (144.0, 6.9, 40.0));
        assert_eq!(f.graph.len(), GRAPH_S as usize);
        assert_eq!(f.graph[GRAPH_S as usize - 1], Some(6.9));
        assert_eq!(f.graph[GRAPH_S as usize - 30], Some(40.0));
        assert_eq!(f.graph[0], None);
        let low = f.low1.unwrap();
        assert!((low - 1000.0 / 6.9).abs() < 0.1, "{low}");
        // Nothing new for 2 s: MangoHud stopped (game closed or no logging).
        assert_eq!(r.poll(now + Duration::from_secs(2)), None);
    }

    #[test]
    fn low1_needs_enough_frames() {
        assert_eq!(low1(&mut [10.0; 10]), None);
        let mut v = vec![10.0; 99];
        v.push(50.0);
        assert_eq!(low1(&mut v), Some(20.0));
    }
}
