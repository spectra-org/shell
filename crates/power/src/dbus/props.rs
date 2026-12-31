//! Reading and following one object's properties.

use std::collections::HashMap;

use spectra_core::rt::stream::{Stream, StreamExt};
use zbus::OwnedVariant as OwnedValue;
use zbus::fdo::PropertiesProxy;
use zbus::names::InterfaceName;

pub type Props = HashMap<String, OwnedValue>;

pub struct Object {
    proxy: PropertiesProxy<'static>,
    iface: InterfaceName<'static>,
}

impl Object {
    pub async fn new<P>(
        conn: &zbus::Connection,
        service: &'static str,
        path: P,
        iface: &'static str,
    ) -> anyhow::Result<Object>
    where
        P: TryInto<zbus::ObjectPath<'static>>,
        P::Error: Into<zbus::Error>,
    {
        let proxy = PropertiesProxy::builder(conn)
            .destination(service)
            .path(path)
            .cache_properties(zbus::proxy::CacheProperties::No)
            .build()
            .await?;
        Ok(Object {
            proxy,
            iface: InterfaceName::from_static_str(iface)?,
        })
    }

    pub async fn all(&self) -> anyhow::Result<Props> {
        Ok(self.proxy.get_all(self.iface.clone()).await?)
    }

    /// One item per PropertiesChanged of the object.
    pub async fn changes(&self) -> anyhow::Result<impl Stream<Item = ()> + Unpin + use<>> {
        Ok(self.proxy.receive_properties_changed().await?.map(|_| ()))
    }

    pub async fn set(&self, name: &str, value: &str) -> anyhow::Result<()> {
        self.proxy
            .set(self.iface.clone(), name, &zbus::Variant::from(value))
            .await?;
        Ok(())
    }
}

pub fn f64_of(p: &Props, k: &str) -> f64 {
    p.get(k).and_then(|v| f64::try_from(v).ok()).unwrap_or(0.0)
}

pub fn i64_of(p: &Props, k: &str) -> i64 {
    p.get(k).and_then(|v| i64::try_from(v).ok()).unwrap_or(0)
}

pub fn u32_of(p: &Props, k: &str) -> u32 {
    p.get(k).and_then(|v| u32::try_from(v).ok()).unwrap_or(0)
}

pub fn bool_of(p: &Props, k: &str) -> bool {
    p.get(k)
        .and_then(|v| bool::try_from(v).ok())
        .unwrap_or(false)
}

pub fn str_of(p: &Props, k: &str) -> String {
    p.get(k)
        .and_then(|v| <&str>::try_from(v).ok().map(str::to_string))
        .unwrap_or_default()
}
