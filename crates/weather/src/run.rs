//! The module's loop. All network work runs in spawned tasks that report over a
//! channel, one at a time; the loop only waits on the bus, that channel and a
//! 60 s tick, so a hung server can't stop it. Timers report over the channel too.

use std::future::Future;
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{Monitor, Roles, WeatherForecast, WeatherInfo};
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::mpsc;
use spectra_core::rt::time::MissedTickBehavior;

use crate::adapters::{ip_locator, weather_provider};
use crate::cache::{self, Cache};
use crate::config::Config;
use crate::http::Http;
use crate::model::{Location, Report};
use crate::provider::{IpLocator, ProviderError, WeatherProvider};
use crate::resolve::Source;
use crate::view;

const TICK: Duration = Duration::from_secs(60);
const IP_LOOKUP_EVERY_S: u64 = 6 * 3600;
const RETRY_FIRST_S: u64 = 30;
const RETRY_MAX_S: u64 = 300;

/// Unix seconds.
pub type Clock = Arc<dyn Fn() -> u64 + Send + Sync>;

pub struct Deps {
    pub weather: Arc<dyn WeatherProvider>,
    pub ip: Option<Arc<dyn IpLocator>>,
    pub clock: Clock,
}

pub fn deps(cfg: &Config, http: Http) -> Deps {
    Deps {
        weather: weather_provider(cfg.provider, http.clone()),
        ip: ip_locator(cfg.ip_lookup, http),
        clock: Arc::new(|| {
            SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .map_or(0, |d| d.as_secs())
        }),
    }
}

enum Msg {
    Located(Result<Location, ProviderError>),
    Fetched(Location, Result<Report, ProviderError>),
    RetryLocate,
    RetryFetch,
}

/// Failed attempts wait 30 s, doubling up to 5 min; a success starts over.
#[derive(Default)]
struct Backoff {
    failures: u32,
    waiting: bool,
}

impl Backoff {
    fn next_delay(&mut self) -> Duration {
        let secs = (RETRY_FIRST_S << self.failures.min(4)).min(RETRY_MAX_S);
        self.failures += 1;
        self.waiting = true;
        Duration::from_secs(secs)
    }
}

/// At least `every` old by the clock, or dated in the future (a clock that was wrong).
fn older_than(now: u64, then: u64, every: u64) -> bool {
    now < then || now - then >= every
}

struct Worker {
    cfg: Config,
    deps: Deps,
    path: PathBuf,
    source: Source,
    cache: Cache,
    /// The last fetch attempt failed while older data is shown.
    stale: bool,
    /// A moved IP location; becomes `cache.location` once a fetch for it works,
    /// so the old report is never shown under the new name.
    moved: Option<Location>,
    /// A request is running.
    busy: bool,
    /// A lookup has worked in this run; until then a failed one keeps retrying.
    looked_up: bool,
    not_found_logged: bool,
    locate: Backoff,
    fetch: Backoff,
    tx: mpsc::UnboundedSender<Msg>,
    monitors: Vec<Monitor>,
    roles: Option<Roles>,
    /// `weather.hidden` as the modes resolve it.
    hidden: bool,
    last_info: WeatherInfo,
    last_forecast: WeatherForecast,
}

fn start_cache(cfg: &Config, source: &Source, path: &Path) -> Cache {
    let key = source.key();
    let mut c = if cfg.enable {
        cache::load(path)
            .filter(|c| c.key == key)
            .unwrap_or_else(|| Cache::new(key))
    } else {
        Cache::new(key)
    };
    if let Source::Coords(l) = source {
        c.location = Some(l.clone());
    }
    c
}

impl Worker {
    fn info(&self) -> WeatherInfo {
        let credit = self.cfg.enable.then(|| self.deps.weather.credit());
        view::info(
            &self.cfg,
            &self.cache,
            self.stale,
            credit,
            &self.monitors,
            &self.roles,
            self.hidden,
        )
    }

    fn publish(&mut self, bus: &Bus) {
        let info = self.info();
        if info != self.last_info {
            self.last_info = info.clone();
            bus.publish(Event::slice(info));
        }
        let forecast = view::forecast(&self.cfg, self.cache.report.as_ref());
        if forecast != self.last_forecast {
            self.last_forecast = forecast.clone();
            bus.publish(Event::WeatherForecastChanged(Arc::new(forecast)));
        }
    }

    fn locate_due(&self, now: u64) -> bool {
        match self.source {
            Source::Place(_) => self.cache.location.is_none(),
            Source::Ip => {
                !self.looked_up
                    || self.cache.location.is_none()
                    || older_than(now, self.cache.located_at, IP_LOOKUP_EVERY_S)
            }
            Source::Coords(_) | Source::Nothing => false,
        }
    }

    fn fetch_due(&self, now: u64) -> bool {
        self.moved.is_some()
            || self.cache.report.is_none()
            || older_than(
                now,
                self.cache.fetched_at,
                u64::from(self.cfg.refresh_min) * 60,
            )
    }

    /// Starts whatever is due, unless a request is running or waiting to retry.
    fn step(&mut self) {
        if !self.cfg.enable || self.busy {
            return;
        }
        let now = (self.deps.clock)();
        if self.locate_due(now) && !self.locate.waiting {
            self.spawn_locate();
            return;
        }
        let target = self.moved.as_ref().or(self.cache.location.as_ref());
        if let Some(at) = target.cloned()
            && self.fetch_due(now)
            && !self.fetch.waiting
        {
            self.spawn_fetch(at);
        }
    }

    fn spawn_locate(&mut self) {
        let tx = self.tx.clone();
        match (&self.source, &self.deps.ip) {
            (Source::Place(query), _) => {
                let (w, q) = (self.deps.weather.clone(), query.clone());
                spectra_core::rt::spawn(async move {
                    let _ = tx.send(Msg::Located(w.geocode(&q).await));
                });
            }
            (Source::Ip, Some(ip)) => {
                let ip = ip.clone();
                spectra_core::rt::spawn(async move {
                    let _ = tx.send(Msg::Located(ip.locate().await));
                });
            }
            _ => return,
        }
        self.busy = true;
    }

    fn spawn_fetch(&mut self, at: Location) {
        self.busy = true;
        let (w, tx) = (self.deps.weather.clone(), self.tx.clone());
        spectra_core::rt::spawn(async move {
            let r = w.fetch(&at).await;
            let _ = tx.send(Msg::Fetched(at, r));
        });
    }

    fn retry_after(&self, delay: Duration, msg: Msg) {
        let tx = self.tx.clone();
        spectra_core::rt::spawn(async move {
            spectra_core::rt::time::sleep(delay).await;
            let _ = tx.send(msg);
        });
    }

    fn on_msg(&mut self, msg: Msg) {
        match msg {
            Msg::Located(Ok(l)) => {
                self.busy = false;
                self.looked_up = true;
                self.locate.failures = 0;
                self.cache.located_at = (self.deps.clock)();
                match &self.cache.location {
                    Some(old) if (old.lat, old.lon) != (l.lat, l.lon) => self.moved = Some(l),
                    _ => {
                        self.moved = None;
                        self.cache.location = Some(l);
                    }
                }
                cache::save(&self.path, &self.cache);
            }
            Msg::Located(Err(e)) => {
                self.busy = false;
                self.log_locate_failure(&e);
                let delay = self.locate.next_delay();
                self.retry_after(delay, Msg::RetryLocate);
            }
            Msg::Fetched(at, Ok(report)) => {
                self.busy = false;
                self.fetch.failures = 0;
                self.stale = false;
                self.moved = None;
                self.cache.location = Some(at);
                self.cache.report = Some(report);
                self.cache.fetched_at = (self.deps.clock)();
                cache::save(&self.path, &self.cache);
            }
            Msg::Fetched(_, Err(e)) => {
                self.busy = false;
                self.stale = self.cache.report.is_some();
                if self.fetch.failures == 0 {
                    eprintln!("weather: fetch failed, retrying: {e}");
                }
                let delay = self.fetch.next_delay();
                self.retry_after(delay, Msg::RetryFetch);
            }
            Msg::RetryLocate => self.locate.waiting = false,
            Msg::RetryFetch => self.fetch.waiting = false,
        }
    }

    /// The first failure of a streak, and a place not found once per run.
    fn log_locate_failure(&mut self, e: &ProviderError) {
        if matches!(self.source, Source::Place(_)) && *e == ProviderError::NotFound {
            if !self.not_found_logged {
                self.not_found_logged = true;
                eprintln!("weather: the configured location was not found, retrying");
            }
        } else if self.locate.failures == 0 {
            eprintln!("weather: finding the location failed, retrying: {e}");
        }
    }
}

/// Subscribes synchronously, so no event is missed once the future is created.
pub fn run(
    bus: Bus,
    cfg: Config,
    deps: Deps,
    cache_path: PathBuf,
) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let source = Source::new(&cfg, deps.ip.is_some());
        let cache = start_cache(&cfg, &source, &cache_path);
        let (tx, mut jobs) = mpsc::unbounded_channel();
        let mut w = Worker {
            cfg,
            deps,
            path: cache_path,
            source,
            cache,
            stale: false,
            moved: None,
            busy: false,
            looked_up: false,
            not_found_logged: false,
            locate: Backoff::default(),
            fetch: Backoff::default(),
            tx,
            monitors: Vec::new(),
            roles: None,
            hidden: false,
            last_info: WeatherInfo::default(),
            last_forecast: WeatherForecast::default(),
        };
        // Before any network: a cached report shows at once.
        w.last_info = w.info();
        w.last_forecast = view::forecast(&w.cfg, w.cache.report.as_ref());
        bus.publish(Event::slice(w.last_info.clone()));
        bus.publish(Event::WeatherForecastChanged(Arc::new(
            w.last_forecast.clone(),
        )));
        // Checks the wall clock, so a refresh catches up after a suspend.
        let mut tick = spectra_core::rt::time::interval(TICK);
        tick.set_missed_tick_behavior(MissedTickBehavior::Delay);
        loop {
            w.step();
            spectra_core::select! {
                ev = rx.recv() => match ev {
                    Ok(Event::WindowsChanged(s)) => w.monitors = s.monitors,
                    Ok(Event::RolesChanged(r)) => w.roles = Some(r),
                    Ok(Event::Settings { feature, values }) if feature == "weather" => w.hidden = spectra_core::reactions::get(&values, "hidden", false),
                    Ok(_) => continue,
                    Err(RecvError::Lagged(n)) => eprintln!("weather: bus lagged, skipped {n} events"),
                    Err(RecvError::Closed) => return Ok(()),
                },
                Some(msg) = jobs.recv() => w.on_msg(msg),
                _ = tick.tick() => {}
            }
            w.publish(&bus);
        }
    }
}
