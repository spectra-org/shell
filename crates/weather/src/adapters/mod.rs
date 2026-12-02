//! The only place that names a provider.

mod ip_api;
mod open_meteo;

use std::fmt;
use std::sync::Arc;

use serde::de::{self, Deserialize, Deserializer, Unexpected, Visitor};

use crate::http::Http;
use crate::provider::{IpLocator, WeatherProvider};

/// The weather source; only Open-Meteo so far.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, serde::Deserialize, schemars::JsonSchema)]
pub enum ProviderKind {
    #[default]
    #[serde(rename = "open-meteo")]
    OpenMeteo,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum IpLookupKind {
    Off,
    #[default]
    IpApi,
}

/// As the config takes it: `"ip-api"` or `false`.
impl schemars::JsonSchema for IpLookupKind {
    fn schema_name() -> std::borrow::Cow<'static, str> {
        "IpLookupKind".into()
    }

    fn json_schema(_: &mut schemars::SchemaGenerator) -> schemars::Schema {
        schemars::json_schema!({
            "description": "`\"ip-api\"` (a lookup over plain http) or `false` (none).",
            "enum": ["ip-api", false]
        })
    }
}

impl serde::Serialize for IpLookupKind {
    fn serialize<S: serde::Serializer>(&self, s: S) -> Result<S::Ok, S::Error> {
        match self {
            IpLookupKind::Off => s.serialize_bool(false),
            IpLookupKind::IpApi => s.serialize_str("ip-api"),
        }
    }
}

/// `"ip-api"` or `false`; `true` names no provider and fails.
impl<'de> Deserialize<'de> for IpLookupKind {
    fn deserialize<D: Deserializer<'de>>(d: D) -> Result<Self, D::Error> {
        struct V;
        impl Visitor<'_> for V {
            type Value = IpLookupKind;

            fn expecting(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
                f.write_str("\"ip-api\" or false")
            }

            fn visit_bool<E: de::Error>(self, v: bool) -> Result<IpLookupKind, E> {
                if v {
                    Err(E::invalid_value(Unexpected::Bool(true), &self))
                } else {
                    Ok(IpLookupKind::Off)
                }
            }

            fn visit_str<E: de::Error>(self, v: &str) -> Result<IpLookupKind, E> {
                match v {
                    "ip-api" => Ok(IpLookupKind::IpApi),
                    _ => Err(E::invalid_value(Unexpected::Str(v), &self)),
                }
            }
        }
        d.deserialize_any(V)
    }
}

pub fn weather_provider(kind: ProviderKind, http: Http) -> Arc<dyn WeatherProvider> {
    match kind {
        ProviderKind::OpenMeteo => Arc::new(open_meteo::OpenMeteo::new(http)),
    }
}

pub fn ip_locator(kind: IpLookupKind, http: Http) -> Option<Arc<dyn IpLocator>> {
    match kind {
        IpLookupKind::Off => None,
        IpLookupKind::IpApi => Some(Arc::new(ip_api::IpApi::new(http))),
    }
}

/// Finite and within the earth's range.
pub(crate) fn valid_coords(lat: f64, lon: f64) -> bool {
    lat.is_finite()
        && lon.is_finite()
        && (-90.0..=90.0).contains(&lat)
        && (-180.0..=180.0).contains(&lon)
}

const MAX_NAME_CHARS: usize = 128;

/// A provider's place name: empty means none, long ones are cut (char-safe).
pub(crate) fn clean_name(name: Option<String>) -> Option<String> {
    name.filter(|n| !n.is_empty())
        .map(|n| n.chars().take(MAX_NAME_CHARS).collect())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::Config;

    #[test]
    fn names_are_capped_by_chars() {
        assert_eq!(clean_name(None), None);
        assert_eq!(clean_name(Some(String::new())), None);
        assert_eq!(clean_name(Some("Wien".into())).as_deref(), Some("Wien"));
        let exact = "é".repeat(MAX_NAME_CHARS);
        assert_eq!(clean_name(Some(exact.clone())), Some(exact.clone()));
        assert_eq!(clean_name(Some(format!("{exact}é"))), Some(exact));
    }

    fn cfg(t: &str) -> Config {
        toml::from_str(t).unwrap()
    }

    #[test]
    fn config_names_map_to_kinds() {
        assert_eq!(cfg("").provider, ProviderKind::OpenMeteo);
        assert_eq!(
            cfg("provider = \"open-meteo\"").provider,
            ProviderKind::OpenMeteo
        );
        assert_eq!(cfg("").ip_lookup, IpLookupKind::IpApi);
        assert_eq!(cfg("ip_lookup = \"ip-api\"").ip_lookup, IpLookupKind::IpApi);
        assert_eq!(cfg("ip_lookup = false").ip_lookup, IpLookupKind::Off);
    }
}
