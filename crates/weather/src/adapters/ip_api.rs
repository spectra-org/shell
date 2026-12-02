//! ip-api.com: approximate location from the caller's IP.

use serde::Deserialize;

use super::{clean_name, valid_coords};
use crate::http::Http;
use crate::model::Location;
use crate::provider::{BoxFuture, IpLocator, ProviderError};

const URL: &str = "http://ip-api.com/json?fields=status,message,city,lat,lon";

pub(super) struct IpApi {
    http: Http,
}

impl IpApi {
    pub(super) fn new(http: Http) -> Self {
        Self { http }
    }
}

#[derive(Deserialize)]
struct Answer {
    status: Option<String>,
    city: Option<String>,
    lat: Option<f64>,
    lon: Option<f64>,
}

fn parse(body: &str) -> Result<Location, ProviderError> {
    let bad = || ProviderError::Failed("unexpected IP lookup answer".into());
    let a: Answer = serde_json::from_str(body).map_err(|_| bad())?;
    if a.status.as_deref() != Some("success") {
        return Err(ProviderError::Failed("IP lookup failed".into()));
    }
    match (a.lat, a.lon) {
        (Some(lat), Some(lon)) if valid_coords(lat, lon) => Ok(Location {
            lat,
            lon,
            name: clean_name(a.city),
        }),
        _ => Err(bad()),
    }
}

impl IpLocator for IpApi {
    fn locate(&self) -> BoxFuture<'_, Result<Location, ProviderError>> {
        Box::pin(async move {
            let body = (self.http)(URL.to_string())
                .await
                .map_err(ProviderError::Failed)?;
            parse(&body)
        })
    }
}

#[cfg(test)]
mod tests {
    use std::sync::{Arc, Mutex};

    use super::*;

    fn fake(body: Result<&'static str, &'static str>) -> (Http, Arc<Mutex<Vec<String>>>) {
        let urls = Arc::new(Mutex::new(Vec::new()));
        let seen = urls.clone();
        let http: Http = Arc::new(move |url| {
            seen.lock().unwrap().push(url);
            Box::pin(async move { body.map(str::to_string).map_err(str::to_string) })
        });
        (http, urls)
    }

    #[spectra_core::rt::test]
    async fn ip_api_success() {
        let (http, urls) = fake(Ok(
            r#"{"status":"success","city":"Vienna","lat":48.2,"lon":16.37}"#,
        ));
        let got = IpApi::new(http).locate().await.unwrap();
        assert_eq!(
            got,
            Location {
                lat: 48.2,
                lon: 16.37,
                name: Some("Vienna".into())
            }
        );
        assert_eq!(urls.lock().unwrap()[0], URL);
    }

    #[test]
    fn long_city_is_capped() {
        let city = "é".repeat(200);
        let body = format!(r#"{{"status":"success","city":"{city}","lat":48.2,"lon":16.37}}"#);
        let name = parse(&body).unwrap().name.unwrap();
        assert_eq!(name.chars().count(), 128);
    }

    #[spectra_core::rt::test]
    async fn ip_api_failure_status_is_error() {
        let (http, _) = fake(Ok(r#"{"status":"fail","message":"reserved range"}"#));
        assert!(matches!(
            IpApi::new(http).locate().await,
            Err(ProviderError::Failed(_))
        ));
    }

    #[spectra_core::rt::test]
    async fn ip_api_out_of_range_is_error() {
        let (http, _) = fake(Ok(r#"{"status":"success","city":"X","lat":200,"lon":1}"#));
        assert!(matches!(
            IpApi::new(http).locate().await,
            Err(ProviderError::Failed(_))
        ));
    }

    #[spectra_core::rt::test]
    async fn http_error_is_failed() {
        let (http, _) = fake(Err("network error"));
        assert!(matches!(
            IpApi::new(http).locate().await,
            Err(ProviderError::Failed(_))
        ));
    }
}
