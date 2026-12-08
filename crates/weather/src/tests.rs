use std::path::PathBuf;
use std::sync::atomic::{AtomicU32, AtomicU64, Ordering};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{
    Monitor, Roles, Snapshot, WeatherCondition, WeatherForecast, WeatherInfo,
};
use spectra_core::rt::BoxFuture;
use spectra_core::rt::sync::broadcast;
use spectra_core::rt::time::Instant;

use crate::cache::{self, Cache};
use crate::model::{Current, Day, Hour, Location, Report};
use crate::provider::{IpLocator, ProviderError, WeatherProvider};
use crate::resolve::{self, Source};
use crate::{Config, Deps, Units, run, view};

const T0: u64 = 1_800_000_000;
const HOUR: u64 = 3600;
const CREDIT: &str = "Fake weather credit";

fn cfg(t: &str) -> Config {
    toml::from_str(t).unwrap()
}

// --- config ---

#[test]
fn config_defaults() {
    let c = cfg("");
    c.validate().unwrap();
    assert!(c.enable);
    assert_eq!(c.location, None);
    assert_eq!(c.name, None);
    assert_eq!(c.units, Units::Metric);
    assert_eq!(c.refresh_min, 30);
    let got = view::info(&c, &Cache::new("k".into()), false, None, &[], &None, false);
    assert_eq!(got, WeatherInfo::default());
    assert!(toml::from_str::<Config>("enabel = true").is_err());
    assert!(toml::from_str::<Config>("[widget]\nsizee = 1").is_err());
    assert!(toml::from_str::<Config>("[modes]\nsharing = \"loud\"").is_err());
    assert!(toml::from_str::<Config>("provider = \"nope\"").is_err());
    assert!(toml::from_str::<Config>("units = \"kelvin\"").is_err());
    assert!(toml::from_str::<Config>("[widget]\nposition = \"left\"").is_err());
}

#[test]
fn ip_lookup_rejects_true_and_unknown_names() {
    assert!(toml::from_str::<Config>("ip_lookup = true").is_err());
    assert!(toml::from_str::<Config>("ip_lookup = \"nope\"").is_err());
    assert!(toml::from_str::<Config>("ip_lookup = 1").is_err());
}

#[test]
fn validate_rejects() {
    let cases: &[(&str, &str)] = &[
        ("location = \"\"", "weather: location"),
        ("location = \"  \"", "weather: location"),
        ("location = \"91,0\"", "weather: location"),
        ("location = \"0,181\"", "weather: location"),
        ("name = \"\"", "weather: name"),
        ("refresh_min = 5", "weather: refresh_min"),
        ("refresh_min = 361", "weather: refresh_min"),
        ("[widget]\nmonitor = \"\"", "weather: widget.monitor"),
        ("[widget]\nsize = 100", "weather: widget.size"),
        ("[widget]\nsize = 1201", "weather: widget.size"),
        (
            "[widget]\nfollow_monitors = [\"\"]",
            "weather: widget.follow_monitors",
        ),
        (
            "[widget]\nfollow_monitors = [\"desc:\"]",
            "weather: widget.follow_monitors",
        ),
        ("[modes]\nNope = \"hidden\"", "weather: modes"),
    ];
    for (t, want) in cases {
        let e = format!("{:#}", cfg(t).validate().unwrap_err());
        assert!(e.starts_with(want), "{t:?} -> {e:?}, want prefix {want:?}");
    }
    cfg("location = \"Vienna, Austria\"\nname = \"Home\"\nrefresh_min = 15\n[widget]\nsize = 160\nposition = \"center\"\n[modes]\nlocked = \"hidden\"")
        .validate()
        .unwrap();
    cfg("location = \"-90, 180\"\nrefresh_min = 360")
        .validate()
        .unwrap();
}

#[test]
fn cache_keys_follow_the_setting() {
    let key = |t: &str, ip: bool| Source::new(&cfg(t), ip).key();
    assert_eq!(key("location = \"48.2,16.4\"", true), "coords:48.2,16.4");
    assert_eq!(key("location = \"48.2, 16.4\"", true), "coords:48.2,16.4");
    assert_eq!(key("location = \"48.20 ,16.40\"", true), "coords:48.2,16.4");
    assert_eq!(key("location = \"Vienna\"", true), "city:Vienna");
    assert_eq!(key("location = \" Vienna \"", false), "city:Vienna");
    assert_eq!(key("", true), "ip");
    assert_ne!(key("", false), "ip");
}

// --- fakes ---

#[derive(Clone, Copy, PartialEq)]
enum Answer {
    Ok,
    Fail,
    NotFound,
    Hang,
}

fn vienna() -> Location {
    Location {
        lat: 48.21,
        lon: 16.37,
        name: Some("Vienna".into()),
    }
}

fn report(temp: f64) -> Report {
    Report {
        current: Current {
            condition: WeatherCondition::Rain,
            is_day: true,
            temp_c: temp,
            feels_like_c: temp - 2.0,
            humidity: 81,
            wind_kmh: 100.0,
        },
        hourly: vec![Hour {
            time: "2026-11-03T14:00".into(),
            condition: WeatherCondition::Rain,
            temp_c: temp,
            precip: Some(40),
        }],
        daily: vec![
            Day {
                date: "2026-11-03".into(),
                condition: WeatherCondition::Rain,
                high_c: Some(20.0),
                low_c: Some(0.0),
                sunrise: Some("2026-11-03T06:55".into()),
                sunset: None,
            },
            Day {
                date: "2026-11-04".into(),
                condition: WeatherCondition::Clear,
                high_c: None,
                low_c: Some(-40.0),
                sunrise: None,
                sunset: None,
            },
        ],
    }
}

struct FakeWeather {
    fetch: Mutex<Answer>,
    geocode: Mutex<Answer>,
    temp: Mutex<f64>,
    /// Seconds since the test began, and where.
    fetches: Mutex<Vec<(u64, Location)>>,
    geocodes: Mutex<Vec<u64>>,
    began: Instant,
}

impl WeatherProvider for FakeWeather {
    fn fetch<'a>(&'a self, at: &'a Location) -> BoxFuture<'a, Result<Report, ProviderError>> {
        let secs = self.began.elapsed().as_secs();
        self.fetches.lock().unwrap().push((secs, at.clone()));
        let answer = *self.fetch.lock().unwrap();
        let temp = *self.temp.lock().unwrap();
        Box::pin(async move {
            match answer {
                Answer::Ok => Ok(report(temp)),
                Answer::Fail => Err(ProviderError::Failed("down".into())),
                Answer::NotFound => Err(ProviderError::NotFound),
                Answer::Hang => std::future::pending().await,
            }
        })
    }

    fn geocode<'a>(&'a self, _query: &'a str) -> BoxFuture<'a, Result<Location, ProviderError>> {
        let secs = self.began.elapsed().as_secs();
        self.geocodes.lock().unwrap().push(secs);
        let answer = *self.geocode.lock().unwrap();
        Box::pin(async move {
            match answer {
                Answer::Ok => Ok(vienna()),
                Answer::Fail => Err(ProviderError::Failed("down".into())),
                Answer::NotFound => Err(ProviderError::NotFound),
                Answer::Hang => std::future::pending().await,
            }
        })
    }

    fn credit(&self) -> &'static str {
        CREDIT
    }
}

struct FakeIp {
    answer: Mutex<Answer>,
    location: Mutex<Location>,
    calls: AtomicU32,
}

impl IpLocator for FakeIp {
    fn locate(&self) -> BoxFuture<'_, Result<Location, ProviderError>> {
        self.calls.fetch_add(1, Ordering::SeqCst);
        let answer = *self.answer.lock().unwrap();
        let location = self.location.lock().unwrap().clone();
        Box::pin(async move {
            match answer {
                Answer::Ok => Ok(location),
                Answer::Fail => Err(ProviderError::Failed("down".into())),
                Answer::NotFound => Err(ProviderError::NotFound),
                Answer::Hang => std::future::pending().await,
            }
        })
    }
}

struct H {
    weather: Arc<FakeWeather>,
    ip: Arc<FakeIp>,
    now: Arc<AtomicU64>,
    path: PathBuf,
    _dir: tempfile::TempDir,
}

impl H {
    fn new() -> Self {
        let dir = tempfile::tempdir().unwrap();
        Self {
            weather: Arc::new(FakeWeather {
                fetch: Mutex::new(Answer::Ok),
                geocode: Mutex::new(Answer::Ok),
                temp: Mutex::new(10.0),
                fetches: Mutex::new(Vec::new()),
                geocodes: Mutex::new(Vec::new()),
                began: Instant::now(),
            }),
            ip: Arc::new(FakeIp {
                answer: Mutex::new(Answer::Ok),
                location: Mutex::new(vienna()),
                calls: AtomicU32::new(0),
            }),
            now: Arc::new(AtomicU64::new(T0)),
            path: dir.path().join("state/weather.json"),
            _dir: dir,
        }
    }

    fn deps(&self, with_ip: bool) -> Deps {
        let now = self.now.clone();
        Deps {
            weather: self.weather.clone(),
            ip: with_ip.then(|| self.ip.clone() as Arc<dyn IpLocator>),
            clock: Arc::new(move || now.load(Ordering::SeqCst)),
        }
    }

    /// Starts a daemon's worth of the module; the same `H` is a restart.
    fn start(&self, toml: &str, with_ip: bool) -> (Bus, broadcast::Receiver<Event>) {
        let bus = Bus::new();
        let rx = bus.subscribe();
        spectra_core::rt::spawn(run(
            bus.clone(),
            cfg(toml),
            self.deps(with_ip),
            self.path.clone(),
        ));
        (bus, rx)
    }

    fn set_fetch(&self, a: Answer) {
        *self.weather.fetch.lock().unwrap() = a;
    }

    fn fetches(&self) -> usize {
        self.weather.fetches.lock().unwrap().len()
    }

    fn fetch_times(&self) -> Vec<u64> {
        let f = self.weather.fetches.lock().unwrap();
        f.iter().map(|(t, _)| *t).collect()
    }

    fn fetched_at(&self) -> Vec<Location> {
        let f = self.weather.fetches.lock().unwrap();
        f.iter().map(|(_, l)| l.clone()).collect()
    }

    fn geocodes(&self) -> usize {
        self.weather.geocodes.lock().unwrap().len()
    }

    fn ip_calls(&self) -> u32 {
        self.ip.calls.load(Ordering::SeqCst)
    }

    fn jump(&self, secs: u64) {
        self.now.fetch_add(secs, Ordering::SeqCst);
    }

    fn write_cache(&self, c: &Cache) {
        std::fs::create_dir_all(self.path.parent().unwrap()).unwrap();
        std::fs::write(&self.path, serde_json::to_string(c).unwrap()).unwrap();
    }

    fn read_cache(&self) -> Cache {
        serde_json::from_str(&std::fs::read_to_string(&self.path).unwrap()).unwrap()
    }
}

fn cached(key: &str, age: u64, temp: f64) -> Cache {
    Cache {
        key: key.into(),
        location: Some(vienna()),
        located_at: T0 - age,
        report: Some(report(temp)),
        fetched_at: T0 - age,
    }
}

#[derive(Default)]
struct Seen {
    infos: Vec<Arc<WeatherInfo>>,
    forecasts: Vec<Arc<WeatherForecast>>,
}

impl Seen {
    fn last(&self) -> &WeatherInfo {
        self.infos.last().expect("no WeatherInfoChanged")
    }
}

async fn drain(rx: &mut broadcast::Receiver<Event>) -> Seen {
    let mut out = Seen::default();
    while let Ok(Ok(ev)) =
        spectra_core::rt::time::timeout(Duration::from_millis(100), rx.recv()).await
    {
        match ev {
            Event::Slice(s) if s.get::<WeatherInfo>().is_some() => out
                .infos
                .push(Arc::new(s.get::<WeatherInfo>().unwrap().clone())),
            Event::WeatherForecastChanged(f) => out.forecasts.push(f),
            _ => {}
        }
    }
    out
}

async fn pass(secs: u64) {
    spectra_core::rt::time::sleep(Duration::from_secs(secs)).await;
}

const COORDS: &str = "location = \"48.2,16.4\"";
const COORDS_KEY: &str = "coords:48.2,16.4";

// --- location ---

#[spectra_core::rt::test(paused)]
async fn coordinates_need_no_lookup() {
    let h = H::new();
    let (_bus, mut rx) = h.start("location = \"48.2, 16.4\"", true);
    let seen = drain(&mut rx).await;
    assert_eq!(h.geocodes(), 0);
    assert_eq!(h.ip_calls(), 0);
    assert_eq!(h.fetches(), 1);
    let at = &h.fetched_at()[0];
    assert_eq!((at.lat, at.lon), (48.2, 16.4));
    assert!(seen.last().current.is_some());
    assert_eq!(seen.last().name, None);
    assert_eq!(h.read_cache().key, COORDS_KEY);
}

#[spectra_core::rt::test(paused)]
async fn configured_name_wins_over_location_name() {
    let h = H::new();
    let (_bus, mut rx) = h.start("location = \"Vienna\"\nname = \"Home\"", false);
    assert_eq!(drain(&mut rx).await.last().name.as_deref(), Some("Home"));
}

#[spectra_core::rt::test(paused)]
async fn configured_location_never_calls_ip() {
    let h = H::new();
    let (_bus, mut rx) = h.start("location = \"Vienna\"", true);
    drain(&mut rx).await;
    h.jump(7 * HOUR);
    pass(61).await;
    assert_eq!(h.ip_calls(), 0);
    assert_eq!(h.geocodes(), 1);
    assert_eq!(h.fetches(), 2);
}

#[spectra_core::rt::test(paused)]
async fn unknown_city_stays_empty_no_ip_lookup() {
    let h = H::new();
    *h.weather.geocode.lock().unwrap() = Answer::NotFound;
    let (_bus, mut rx) = h.start("location = \"Vienan\"", true);
    let seen = drain(&mut rx).await;
    assert_eq!(seen.last().current, None);
    assert_eq!(h.geocodes(), 1);
    // The same schedule as a failed fetch.
    pass(95).await;
    assert_eq!(
        *h.weather.geocodes.lock().unwrap(),
        vec![0, 30, 90],
        "geocode attempts"
    );
    assert_eq!(h.ip_calls(), 0);
    assert_eq!(h.fetches(), 0);
}

#[spectra_core::rt::test(paused)]
async fn city_is_geocoded_once() {
    let h = H::new();
    let (_bus, mut rx) = h.start("location = \"Vienna\"", false);
    let seen = drain(&mut rx).await;
    assert_eq!(seen.last().name.as_deref(), Some("Vienna"));
    h.jump(2 * HOUR);
    pass(61).await;
    h.jump(2 * HOUR);
    pass(61).await;
    assert_eq!(h.fetches(), 3);
    assert_eq!(h.geocodes(), 1);
    // A restart on the same cache keeps the location.
    let (_bus2, mut rx2) = h.start("location = \"Vienna\"", false);
    let seen = drain(&mut rx2).await;
    assert_eq!(h.geocodes(), 1);
    assert_eq!(seen.last().name.as_deref(), Some("Vienna"));
    assert_eq!(h.read_cache().key, "city:Vienna");
}

#[spectra_core::rt::test(paused)]
async fn geocode_survives_a_failed_fetch() {
    let h = H::new();
    h.set_fetch(Answer::Fail);
    let (_bus, mut rx) = h.start("location = \"Vienna\"", false);
    drain(&mut rx).await;
    assert_eq!(h.geocodes(), 1);
    let c = h.read_cache();
    assert_eq!(c.location, Some(vienna()));
    assert_eq!(c.report, None);
}

#[spectra_core::rt::test(paused)]
async fn ip_lookup_at_start_and_after_6h() {
    let h = H::new();
    let (_bus, mut rx) = h.start("", true);
    let seen = drain(&mut rx).await;
    assert_eq!(h.ip_calls(), 1);
    assert_eq!(h.fetches(), 1);
    assert_eq!(seen.last().name.as_deref(), Some("Vienna"));
    h.jump(5 * HOUR);
    pass(61).await;
    assert_eq!(h.ip_calls(), 1);
    h.jump(HOUR);
    pass(61).await;
    assert_eq!(h.ip_calls(), 2);
    // At every start, even with a fresh location.
    let (_bus2, mut rx2) = h.start("", true);
    drain(&mut rx2).await;
    assert_eq!(h.ip_calls(), 3);
}

#[spectra_core::rt::test(paused)]
async fn failed_ip_lookup_keeps_last_location() {
    let h = H::new();
    let (_bus, mut rx) = h.start("", true);
    drain(&mut rx).await;
    assert_eq!(h.fetches(), 1);
    *h.ip.answer.lock().unwrap() = Answer::Fail;
    h.jump(6 * HOUR);
    pass(61).await;
    let calls = h.ip_calls();
    assert!(calls >= 2, "{calls}");
    // The refresh still goes to the last location, and data stays fresh.
    assert_eq!(h.fetches(), 2);
    assert_eq!(h.fetched_at()[1], vienna());
    let seen = drain(&mut rx).await;
    assert_eq!(seen.last().name.as_deref(), Some("Vienna"));
    assert!(!seen.last().stale);
    assert_eq!(h.read_cache().location, Some(vienna()));
    // It retries, and a later success is taken.
    *h.ip.answer.lock().unwrap() = Answer::Ok;
    pass(31).await;
    assert_eq!(h.ip_calls(), calls + 1);
    assert_eq!(h.read_cache().located_at, T0 + 6 * HOUR);
}

#[spectra_core::rt::test(paused)]
async fn failed_ip_lookup_retries_with_backoff() {
    let h = H::new();
    *h.ip.answer.lock().unwrap() = Answer::Fail;
    let (_bus, mut rx) = h.start("", true);
    let seen = drain(&mut rx).await;
    assert_eq!(seen.last().current, None);
    assert_eq!(h.ip_calls(), 1);
    assert_eq!(h.fetches(), 0);
    pass(29).await;
    assert_eq!(h.ip_calls(), 1);
    pass(2).await;
    assert_eq!(h.ip_calls(), 2);
    pass(60).await;
    assert_eq!(h.ip_calls(), 3);
    *h.ip.answer.lock().unwrap() = Answer::Ok;
    pass(120).await;
    assert_eq!(h.ip_calls(), 4);
    assert_eq!(h.fetches(), 1);
}

#[spectra_core::rt::test(paused)]
async fn failed_start_lookup_retries_with_a_fresh_cached_location() {
    let h = H::new();
    let mut c = cached("ip", HOUR, 7.0);
    c.fetched_at = T0;
    h.write_cache(&c);
    *h.ip.answer.lock().unwrap() = Answer::Fail;
    let (_bus, mut rx) = h.start("", true);
    drain(&mut rx).await;
    assert_eq!(h.ip_calls(), 1);
    pass(29).await; // Now just past 29 s.
    assert_eq!(h.ip_calls(), 1);
    pass(2).await;
    assert_eq!(h.ip_calls(), 2, "retry at 30 s");
    pass(58).await;
    assert_eq!(h.ip_calls(), 2);
    pass(2).await;
    assert_eq!(h.ip_calls(), 3, "retry at 90 s");
    *h.ip.answer.lock().unwrap() = Answer::Ok;
    pass(120).await;
    assert_eq!(h.ip_calls(), 4, "retry at 210 s succeeds");
    assert_eq!(h.read_cache().located_at, T0);
    // A success ends the retries until the next 6 h are up.
    pass(1000).await;
    assert_eq!(h.ip_calls(), 4);
    assert_eq!(h.fetches(), 0, "the cached report is still fresh");
}

#[spectra_core::rt::test(paused)]
async fn moved_ip_location_refetches_and_keeps_old_name_until_it_works() {
    let h = H::new();
    let (_bus, mut rx) = h.start("", true);
    drain(&mut rx).await;
    assert_eq!(h.fetches(), 1);
    let graz = Location {
        lat: 47.07,
        lon: 15.44,
        name: Some("Graz".into()),
    };
    *h.ip.location.lock().unwrap() = graz.clone();
    h.set_fetch(Answer::Fail);
    // A restart: a fresh report, but the lookup finds a new place.
    let (_bus2, mut rx2) = h.start("", true);
    let seen = drain(&mut rx2).await;
    assert_eq!(
        h.fetches(),
        2,
        "a move fetches although the report is fresh"
    );
    assert_eq!(h.fetched_at()[1], graz);
    // Vienna's data must not be shown under Graz's name.
    assert_eq!(seen.last().name.as_deref(), Some("Vienna"));
    assert!(seen.last().stale);
    h.set_fetch(Answer::Ok);
    pass(31).await;
    let seen = drain(&mut rx2).await;
    assert_eq!(seen.last().name.as_deref(), Some("Graz"));
    assert!(!seen.last().stale);
    assert_eq!(h.read_cache().location, Some(graz));
}

#[spectra_core::rt::test(paused)]
async fn no_location_no_ip_makes_no_request() {
    let h = H::new();
    let (_bus, mut rx) = h.start("ip_lookup = false", false);
    let seen = drain(&mut rx).await;
    assert_eq!(seen.last().current, None);
    h.jump(24 * HOUR);
    pass(121).await;
    assert_eq!(h.fetches(), 0);
    assert_eq!(h.geocodes(), 0);
    assert!(!h.path.exists());
}

#[spectra_core::rt::test(paused)]
async fn disabled_makes_no_request() {
    let h = H::new();
    h.write_cache(&cached(COORDS_KEY, 0, 10.0));
    let (_bus, mut rx) = h.start("enable = false\nlocation = \"48.2,16.4\"", true);
    let seen = drain(&mut rx).await;
    assert_eq!(seen.infos.len(), 1);
    assert!(!seen.last().enable);
    assert_eq!(seen.last().current, None);
    h.jump(24 * HOUR);
    pass(121).await;
    assert_eq!(h.fetches(), 0);
    assert_eq!(h.geocodes(), 0);
    assert_eq!(h.ip_calls(), 0);
}

// --- never block; failure handling ---

#[spectra_core::rt::test(paused)]
async fn publishes_cache_before_network() {
    let h = H::new();
    h.write_cache(&cached(COORDS_KEY, 2 * HOUR, 7.0));
    h.set_fetch(Answer::Hang);
    let (_bus, mut rx) = h.start(COORDS, false);
    let seen = drain(&mut rx).await;
    assert_eq!(h.fetches(), 1, "the report is due");
    assert_eq!(seen.infos.len(), 1);
    let cur = seen.infos[0].current.as_ref().expect("cached current");
    assert_eq!(cur.temp, 7.0);
    assert_eq!(cur.updated, T0 - 2 * HOUR);
    assert!(!seen.infos[0].stale);
    assert_eq!(seen.forecasts.len(), 1);
    assert_eq!(seen.forecasts[0].hourly[0].temp, 7.0);
}

#[spectra_core::rt::test(paused)]
async fn hung_fetch_does_not_block_events() {
    let h = H::new();
    h.set_fetch(Answer::Hang);
    let (bus, mut rx) = h.start(
        "location = \"48.2,16.4\"\n[modes]\nsharing = \"hidden\"",
        false,
    );
    assert!(!drain(&mut rx).await.last().hidden);
    bus.publish(weather_hidden(true));
    let seen = drain(&mut rx).await;
    assert_eq!(seen.infos.len(), 1);
    assert!(seen.last().hidden);
}

#[spectra_core::rt::test(paused)]
async fn at_most_one_request_runs() {
    let h = H::new();
    h.set_fetch(Answer::Hang);
    let (_bus, mut rx) = h.start(COORDS, false);
    drain(&mut rx).await;
    assert_eq!(h.fetches(), 1);
    h.jump(2 * HOUR);
    pass(190).await;
    assert_eq!(h.fetches(), 1, "a due refresh waits for the running fetch");

    // Nor does a lookup overlap with a fetch.
    let h = H::new();
    *h.ip.answer.lock().unwrap() = Answer::Hang;
    h.write_cache(&cached("ip", 2 * HOUR, 7.0));
    let (_bus, mut rx) = h.start("", true);
    drain(&mut rx).await;
    pass(190).await;
    assert_eq!(h.ip_calls(), 1);
    assert_eq!(h.fetches(), 0);
}

#[spectra_core::rt::test(paused)]
async fn fetch_failure_keeps_data_and_marks_stale() {
    let h = H::new();
    let (_bus, mut rx) = h.start(COORDS, false);
    let seen = drain(&mut rx).await;
    assert!(!seen.last().stale);
    let before = seen.last().current.clone().unwrap();
    h.set_fetch(Answer::Fail);
    h.jump(2 * HOUR);
    pass(61).await;
    let seen = drain(&mut rx).await;
    assert!(seen.last().stale);
    assert_eq!(seen.last().current.as_ref(), Some(&before));
    assert_eq!(h.read_cache().fetched_at, T0, "a failure writes nothing");
    h.set_fetch(Answer::Ok);
    *h.weather.temp.lock().unwrap() = 11.0;
    pass(31).await;
    let seen = drain(&mut rx).await;
    assert!(!seen.last().stale);
    assert_eq!(seen.last().current.as_ref().unwrap().temp, 11.0);
    assert_eq!(seen.last().current.as_ref().unwrap().updated, T0 + 2 * HOUR);
    assert_eq!(h.read_cache().fetched_at, T0 + 2 * HOUR);
}

#[spectra_core::rt::test(paused)]
async fn failure_without_data_is_not_stale() {
    let h = H::new();
    h.set_fetch(Answer::Fail);
    let (_bus, mut rx) = h.start(COORDS, false);
    let seen = drain(&mut rx).await;
    assert_eq!(seen.last().current, None);
    assert!(!seen.last().stale);
}

#[spectra_core::rt::test(paused)]
async fn retries_with_backoff() {
    let h = H::new();
    h.set_fetch(Answer::Fail);
    let (_bus, _rx) = h.start(COORDS, false);
    pass(1100).await;
    assert_eq!(h.fetch_times(), vec![0, 30, 90, 210, 450, 750, 1050]);
}

#[spectra_core::rt::test(paused)]
async fn success_resets_the_backoff() {
    let h = H::new();
    h.set_fetch(Answer::Fail);
    let (_bus, _rx) = h.start(COORDS, false);
    pass(100).await; // attempts at 0, 30, 90; the next is due at 210.
    h.set_fetch(Answer::Ok);
    pass(120).await;
    assert_eq!(h.fetches(), 4);
    h.set_fetch(Answer::Fail);
    h.jump(2 * HOUR);
    pass(25).await; // Now 245 s; the tick at 240 s fetched again.
    assert_eq!(h.fetch_times(), vec![0, 30, 90, 210, 240]);
    pass(90).await; // Back to 30 s, then 60 s.
    assert_eq!(h.fetch_times(), vec![0, 30, 90, 210, 240, 270, 330]);
}

#[spectra_core::rt::test(paused)]
async fn clock_refresh_respects_the_backoff() {
    let h = H::new();
    let (_bus, _rx) = h.start(COORDS, false);
    pass(5).await;
    assert_eq!(h.fetches(), 1);
    h.set_fetch(Answer::Fail);
    h.jump(2 * HOUR);
    // A tick at 60 s is the first failure; every later tick still sees it due.
    pass(510).await;
    assert_eq!(h.fetch_times(), vec![0, 60, 90, 150, 270, 510]);
}

// --- refresh ---

#[spectra_core::rt::test(paused)]
async fn refreshes_after_wall_clock_jump() {
    let h = H::new();
    let (_bus, mut rx) = h.start(COORDS, false);
    drain(&mut rx).await;
    assert_eq!(h.fetches(), 1);
    h.jump(2 * HOUR);
    pass(60).await;
    assert_eq!(h.fetches(), 2);
    let seen = drain(&mut rx).await;
    assert_eq!(seen.last().current.as_ref().unwrap().updated, T0 + 2 * HOUR);
}

#[spectra_core::rt::test(paused)]
async fn no_refresh_before_due() {
    let h = H::new();
    let (_bus, mut rx) = h.start(COORDS, false);
    drain(&mut rx).await;
    h.jump(29 * 60);
    pass(180).await;
    assert_eq!(h.fetches(), 1);
    h.jump(60);
    pass(60).await;
    assert_eq!(h.fetches(), 2);
}

#[spectra_core::rt::test(paused)]
async fn a_report_from_the_future_refreshes() {
    let h = H::new();
    let mut c = cached(COORDS_KEY, 0, 7.0);
    c.fetched_at = T0 + 1000 * HOUR;
    h.write_cache(&c);
    let (_bus, mut rx) = h.start(COORDS, false);
    drain(&mut rx).await;
    assert_eq!(h.fetches(), 1);
    assert_eq!(h.read_cache().fetched_at, T0);
}

// --- cache ---

#[spectra_core::rt::test(paused)]
async fn cache_for_other_location_is_ignored() {
    for key in ["coords:1,1", "city:Vienna", "ip"] {
        let h = H::new();
        h.write_cache(&cached(key, 0, 7.0));
        h.set_fetch(Answer::Hang);
        let (_bus, mut rx) = h.start(COORDS, false);
        let seen = drain(&mut rx).await;
        assert_eq!(seen.infos.len(), 1, "{key}");
        assert_eq!(seen.last().current, None, "{key}");
        assert_eq!(seen.last().name, None, "{key}");
        assert_eq!(seen.forecasts[0].hourly.len(), 0, "{key}");
        assert_eq!(h.fetches(), 1, "{key}");
    }
}

#[spectra_core::rt::test(paused)]
async fn corrupt_cache_is_ignored() {
    for junk in ["{nope", "", "{\"key\":\"coords:48.2,16.4\"}", "[1,2]"] {
        let h = H::new();
        std::fs::create_dir_all(h.path.parent().unwrap()).unwrap();
        std::fs::write(&h.path, junk).unwrap();
        h.set_fetch(Answer::Hang);
        let (_bus, mut rx) = h.start(COORDS, false);
        let seen = drain(&mut rx).await;
        assert_eq!(seen.last().current, None, "{junk:?}");
        assert_eq!(h.fetches(), 1, "{junk:?}");
    }
}

#[spectra_core::rt::test(paused)]
async fn cache_survives_restart() {
    let h = H::new();
    let (_bus, mut rx) = h.start(COORDS, false);
    let first = drain(&mut rx).await;
    assert_eq!(h.fetches(), 1);
    h.jump(HOUR / 4);
    let (_bus2, mut rx2) = h.start(COORDS, false);
    let seen = drain(&mut rx2).await;
    assert_eq!(h.fetches(), 1, "fresh: no fetch");
    assert_eq!(seen.last().current, first.last().current);
    assert_eq!(seen.forecasts.len(), 1);
    assert_eq!(seen.forecasts[0], *first.forecasts.last().unwrap());
}

#[spectra_core::rt::test(paused)]
async fn save_error_changes_nothing_else() {
    let mut h = H::new();
    // A file where the state directory should be.
    let dir = h.path.parent().unwrap().to_path_buf();
    std::fs::write(&dir, "").unwrap();
    h.path = dir.join("weather.json");
    let (_bus, mut rx) = h.start(COORDS, false);
    let seen = drain(&mut rx).await;
    assert!(seen.last().current.is_some());
    assert!(!seen.last().stale);
    pass(120).await;
    assert_eq!(h.fetches(), 1, "the report is held in memory");
}

/// Anyone reading the cache file relies on this shape.
#[test]
fn cache_file_shape_is_stable() {
    let text = r#"{
      "key": "coords:48.2,16.4",
      "location": {"lat": 48.2, "lon": 16.4, "name": null},
      "located_at": 1800000000,
      "report": {
        "current": {"condition": "rain", "is_day": true, "temp_c": 12.3, "feels_like_c": 10.1, "humidity": 81, "wind_kmh": 14.0},
        "hourly": [{"time": "2026-11-03T14:00", "condition": "rain", "temp_c": 12.0, "precip": 40}],
        "daily": [{"date": "2026-11-03", "condition": "rain", "high_c": 14.2, "low_c": 8.9, "sunrise": "2026-11-03T06:55", "sunset": null}]
      },
      "fetched_at": 1800000000
    }"#;
    let dir = tempfile::tempdir().unwrap();
    let p = dir.path().join("weather.json");
    std::fs::write(&p, text).unwrap();
    let c = cache::load(&p).unwrap();
    assert_eq!(c.key, COORDS_KEY);
    assert_eq!(c.report.as_ref().unwrap().current.temp_c, 12.3);
    let p2 = dir.path().join("sub/again.json");
    cache::save(&p2, &c);
    assert_eq!(cache::load(&p2).unwrap(), c);
    assert!(!p2.with_extension("json.tmp").exists());
}

// --- publishing ---

#[spectra_core::rt::test(paused)]
async fn units_convert_when_publishing() {
    let h = H::new();
    let (_bus, mut rx) = h.start("location = \"48.2,16.4\"\nunits = \"imperial\"", false);
    let seen = drain(&mut rx).await;
    let info = seen.last();
    assert_eq!(info.units, "imperial");
    let cur = info.current.as_ref().unwrap();
    assert_eq!(cur.temp, 50.0);
    assert_eq!(cur.feels_like, 46.4);
    assert_eq!(cur.wind, 62.1);
    assert_eq!(cur.high, Some(68.0));
    assert_eq!(cur.low, Some(32.0));
    let f = seen.forecasts.last().unwrap();
    assert_eq!(f.hourly[0].temp, 50.0);
    assert_eq!(f.daily[0].high, Some(68.0));
    assert_eq!(f.daily[0].low, Some(32.0));
    assert_eq!(f.daily[1].high, None);
    assert_eq!(f.daily[1].low, Some(-40.0));
    // The cache stays metric.
    assert_eq!(h.read_cache().report.unwrap().current.temp_c, 10.0);
}

#[spectra_core::rt::test(paused)]
async fn metric_values_are_rounded_and_keep_their_extras() {
    let h = H::new();
    *h.weather.temp.lock().unwrap() = 12.345;
    let (_bus, mut rx) = h.start(COORDS, false);
    let seen = drain(&mut rx).await;
    let cur = seen.last().current.clone().unwrap();
    assert_eq!(cur.temp, 12.3);
    assert_eq!(cur.feels_like, 10.3);
    assert_eq!(cur.wind, 100.0);
    assert_eq!(cur.humidity, 81);
    assert_eq!(cur.condition, WeatherCondition::Rain);
    assert!(cur.is_day);
    assert_eq!(cur.high, Some(20.0));
    assert_eq!(cur.low, Some(0.0));
    assert_eq!(cur.updated, T0);
    let f = seen.forecasts.last().unwrap();
    assert_eq!(f.hourly[0].temp, 12.3);
    assert_eq!(f.hourly[0].precip, Some(40));
    assert_eq!(f.daily[0].sunrise.as_deref(), Some("2026-11-03T06:55"));
    assert_eq!(f.daily.len(), 2);
}

#[test]
fn high_and_low_may_be_missing() {
    let c = cfg("");
    let mut cache = cached("k", 0, 10.0);
    cache.report.as_mut().unwrap().daily.clear();
    let i = view::info(&c, &cache, false, None, &[], &None, false);
    let cur = i.current.unwrap();
    assert_eq!((cur.high, cur.low), (None, None));
}

#[spectra_core::rt::test(paused)]
async fn forecast_is_published_at_start_and_on_change_only() {
    let h = H::new();
    h.write_cache(&cached(COORDS_KEY, 2 * HOUR, 10.0));
    let (_bus, mut rx) = h.start(COORDS, false);
    let seen = drain(&mut rx).await;
    assert_eq!(h.fetches(), 1);
    // The cached forecast at start; the fetched one is identical.
    assert_eq!(seen.forecasts.len(), 1);
    assert_eq!(seen.infos.len(), 2, "updated changed");
    *h.weather.temp.lock().unwrap() = 11.0;
    h.jump(2 * HOUR);
    pass(61).await;
    let seen = drain(&mut rx).await;
    assert_eq!(seen.forecasts.len(), 1);
    assert_eq!(seen.forecasts[0].hourly[0].temp, 11.0);
}

#[spectra_core::rt::test(paused)]
async fn hidden_follows_modes() {
    let h = H::new();
    let (bus, mut rx) = h.start("ip_lookup = false\n[modes]\nsharing = \"hidden\"", false);
    let seen = drain(&mut rx).await;
    assert_eq!(seen.infos.len(), 1);
    assert!(!seen.last().hidden);
    bus.publish(weather_hidden(false));
    assert!(drain(&mut rx).await.infos.is_empty());
    bus.publish(weather_hidden(true));
    assert!(drain(&mut rx).await.last().hidden);
    bus.publish(weather_hidden(false));
    assert!(!drain(&mut rx).await.last().hidden);
}

fn mon(name: &str) -> Monitor {
    Monitor {
        name: name.into(),
        x: 0,
        width: 1,
        height: 1,
        active_ws: 1,
        special_ws: None,
        description: format!("desc {name}"),
        ..Default::default()
    }
}

fn roles() -> Roles {
    Roles {
        main: Some("DP-1".into()),
        comms: Some("DP-3".into()),
        media: None,
        ..Default::default()
    }
}

#[test]
fn widget_monitor_falls_back_to_main() {
    let t = |spec: &str, ms: &[Monitor]| resolve::widget_monitors(spec, ms, &roles());
    let ms = [mon("DP-1"), mon("DP-2"), mon("DP-3")];
    assert_eq!(t("main", &ms), vec!["DP-1"]);
    assert_eq!(t("DP-2", &ms), vec!["DP-2"]);
    assert_eq!(t("comms", &ms), vec!["DP-3"]);
    assert_eq!(t("desc:desc DP", &ms), vec!["DP-1", "DP-2", "DP-3"]);
    assert_eq!(t("media", &ms), vec!["DP-1"]);
    assert_eq!(t("HDMI-A-1", &ms), vec!["DP-1"]);
    assert!(t("HDMI-A-1", &[mon("DP-2")]).is_empty());
}

#[spectra_core::rt::test(paused)]
async fn widget_monitors_are_empty_until_roles_are_known() {
    let h = H::new();
    let (bus, mut rx) = h.start("ip_lookup = false\n[widget]\nmonitor = \"DP-2\"", false);
    drain(&mut rx).await;
    bus.publish(Event::WindowsChanged(Snapshot {
        monitors: vec![mon("DP-1"), mon("DP-2")],
        windows: vec![],
    }));
    assert!(drain(&mut rx).await.infos.is_empty());
    bus.publish(Event::RolesChanged(roles()));
    let seen = drain(&mut rx).await;
    assert_eq!(seen.last().widget.monitors, vec!["DP-2"]);
    assert_eq!(seen.last().widget.monitor, "DP-2");
    assert_eq!(seen.last().widget.position, "top-right");
    assert_eq!(seen.last().widget.size, 360);
}

#[spectra_core::rt::test(paused)]
async fn credit_comes_from_provider() {
    let h = H::new();
    let (_bus, mut rx) = h.start(COORDS, false);
    assert_eq!(drain(&mut rx).await.last().credit.as_deref(), Some(CREDIT));
}

#[test]
fn widget_follow_config() {
    assert!(toml::from_str::<Config>("[widget]\nfollow = \"always\"").is_err());
    assert!(toml::from_str::<Config>("[widget]\nfollow_monitors = \"DP-1\"").is_err());
    let ms = [mon("DP-1"), mon("DP-2"), mon("DP-3")];
    let w = |t: &str| {
        let c = cfg(t);
        c.validate().unwrap();
        view::info(
            &c,
            &Cache::new("k".into()),
            false,
            None,
            &ms,
            &Some(roles()),
            false,
        )
        .widget
    };
    let d = w("");
    assert_eq!(d.follow, "covered");
    assert!(d.follow_monitors.is_empty());
    assert!(d.follow_targets.is_empty());
    let got = w("[widget]\nfollow = \"busy\"\nfollow_monitors = [\"DP-2\", \"comms\", \"media\"]");
    assert_eq!(got.follow, "busy");
    assert_eq!(got.follow_monitors, vec!["DP-2", "comms", "media"]);
    assert_eq!(got.follow_targets, vec!["DP-2", "DP-3"]);
    assert_eq!(w("[widget]\nfollow = \"off\"").follow, "off");
    // Until roles are known nothing resolves.
    let c = cfg("[widget]\nfollow_monitors = [\"DP-2\"]");
    let got = view::info(&c, &Cache::new("k".into()), false, None, &ms, &None, false).widget;
    assert!(got.follow_targets.is_empty());
}

#[test]
fn widget_place_config() {
    let w = |t: &str| {
        let c = cfg(t);
        c.validate().unwrap();
        view::info(&c, &Cache::new("k".into()), false, None, &[], &None, false).widget
    };
    let d = w("");
    assert_eq!((d.place.as_str(), d.dock.as_str()), ("float", "panel"));
    let got = w("[widget]\nplace = \"dock\"\ndock = \"card\"");
    assert_eq!((got.place.as_str(), got.dock.as_str()), ("dock", "card"));
    assert!(toml::from_str::<Config>("[widget]\ndock = \"bar\"").is_err());
    let c = cfg("[widget]\nplace = \"dock\"\nposition = \"center\"");
    let e = format!("{:#}", c.validate().unwrap_err());
    assert!(e.starts_with("weather: widget.place"), "{e}");
}

#[test]
fn widget_look_and_hours_config() {
    let w = |t: &str| {
        let c = cfg(t);
        c.validate().unwrap();
        view::info(&c, &Cache::new("k".into()), false, None, &[], &None, false).widget
    };
    let d = w("");
    assert_eq!((d.look.as_str(), d.hours.as_str()), ("tiles", "curve"));
    for l in ["hero", "tiles", "minimal"] {
        assert_eq!(w(&format!("[widget]\nlook = \"{l}\"")).look, l);
    }
    for h in ["curve", "columns", "toggle"] {
        assert_eq!(w(&format!("[widget]\nhours = \"{h}\"")).hours, h);
    }
    assert!(toml::from_str::<Config>("[widget]\nlook = \"card\"").is_err());
    assert!(toml::from_str::<Config>("[widget]\nhours = \"strip\"").is_err());
}

/// `weather.hidden` as the modes resolve it.
fn weather_hidden(on: bool) -> Event {
    Event::Settings {
        feature: "weather".into(),
        values: [("hidden".to_string(), on.into())].into(),
    }
}

#[test]
fn widget_single_monitor_hide() {
    let w = |t: &str, ms: &[Monitor]| {
        view::info(
            &cfg(t),
            &Cache::new("k".into()),
            false,
            None,
            ms,
            &Some(roles()),
            false,
        )
        .widget
        .monitors
    };
    let hide = "[widget]\nsingle_monitor = \"hide\"";
    assert!(w(hide, &[mon("DP-1")]).is_empty());
    assert_eq!(w(hide, &[mon("DP-1"), mon("DP-2")]), vec!["DP-1"]);
    assert_eq!(w("", &[mon("DP-1")]), vec!["DP-1"]);
}
