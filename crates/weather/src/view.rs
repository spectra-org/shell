//! What gets published: the metric model in the configured units.

use spectra_core::model::{
    Monitor, Roles, WeatherCurrent, WeatherDay, WeatherForecast, WeatherHour, WeatherInfo,
    WeatherWidgetInfo,
};

use crate::cache::Cache;
use crate::config::{Config, Units};
use crate::model::Report;

fn round(v: f64) -> f64 {
    (v * 10.0).round() / 10.0
}

fn temp(units: Units, c: f64) -> f64 {
    round(match units {
        Units::Metric => c,
        Units::Imperial => c * 9.0 / 5.0 + 32.0,
    })
}

fn wind(units: Units, kmh: f64) -> f64 {
    round(match units {
        Units::Metric => kmh,
        Units::Imperial => kmh * 0.621371,
    })
}

fn current(units: Units, report: &Report, updated: u64) -> WeatherCurrent {
    let c = &report.current;
    let today = report.daily.first();
    WeatherCurrent {
        condition: c.condition,
        is_day: c.is_day,
        temp: temp(units, c.temp_c),
        feels_like: temp(units, c.feels_like_c),
        humidity: c.humidity,
        wind: wind(units, c.wind_kmh),
        high: today.and_then(|d| d.high_c).map(|v| temp(units, v)),
        low: today.and_then(|d| d.low_c).map(|v| temp(units, v)),
        updated,
    }
}

pub fn info(
    cfg: &Config,
    cache: &Cache,
    stale: bool,
    credit: Option<&str>,
    monitors: &[Monitor],
    roles: &Option<Roles>,
    hidden: bool,
) -> WeatherInfo {
    // Until roles are known no spec can resolve: leave the monitors empty.
    let targets = match roles {
        Some(r) => cfg.widget.single_monitor.apply(
            spectra_core::model::widget_monitors_for("weather", &cfg.widget.monitor, monitors, r),
            monitors,
        ),
        None => Vec::new(),
    };
    WeatherInfo {
        enable: cfg.enable,
        units: cfg.units.as_str().into(),
        name: cfg
            .name
            .clone()
            .or_else(|| cache.location.as_ref().and_then(|l| l.name.clone())),
        credit: credit.map(Into::into),
        current: cache
            .report
            .as_ref()
            .map(|r| current(cfg.units, r, cache.fetched_at)),
        stale,
        widget: WeatherWidgetInfo {
            enable: cfg.widget.enable,
            monitor: cfg.widget.monitor.clone(),
            monitors: targets,
            position: cfg.widget.position.as_str().into(),
            size: cfg.widget.size,
            follow: cfg.widget.follow.as_str().into(),
            follow_monitors: cfg.widget.follow_monitors.clone(),
            follow_targets: match roles {
                Some(r) => r.select_ordered(&cfg.widget.follow_monitors, monitors),
                None => Vec::new(),
            },
            place: cfg.widget.place.as_str().into(),
            dock: cfg.widget.dock.as_str().into(),
            look: cfg.widget.look.as_str().into(),
            hours: cfg.widget.hours.as_str().into(),
        },
        hidden,
    }
}

pub fn forecast(cfg: &Config, report: Option<&Report>) -> WeatherForecast {
    let Some(r) = report else {
        return WeatherForecast::default();
    };
    let u = cfg.units;
    WeatherForecast {
        hourly: r
            .hourly
            .iter()
            .map(|h| WeatherHour {
                time: h.time.clone(),
                condition: h.condition,
                temp: temp(u, h.temp_c),
                precip: h.precip,
            })
            .collect(),
        daily: r
            .daily
            .iter()
            .map(|d| WeatherDay {
                date: d.date.clone(),
                condition: d.condition,
                high: d.high_c.map(|v| temp(u, v)),
                low: d.low_c.map(|v| temp(u, v)),
                sunrise: d.sunrise.clone(),
                sunset: d.sunset.clone(),
            })
            .collect(),
    }
}
