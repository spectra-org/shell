//! Port and adapter for the session bus questions the checks ask. Only
//! name-owner queries and the activatable list (never a call that
//! D-Bus-activates a service); the keyring's `Locked` is read only from an
//! owner already running, addressed by its unique name.

use crate::units::BoxFut;

pub trait SessionBus: Send + Sync {
    /// The pid of `name`'s owner; `None`: no owner (or no bus).
    fn owner_pid<'a>(&'a self, name: &'a str) -> BoxFut<'a, Option<u32>>;
    /// `name` would start on demand.
    fn activatable<'a>(&'a self, name: &'a str) -> BoxFut<'a, bool>;
    /// The default collection's `Locked`; `None`: no running Secret
    /// Service or no default collection.
    fn keyring_locked(&self) -> BoxFut<'_, Option<bool>>;
}

pub const SECRETS: &str = "org.freedesktop.secrets";

/// The real session bus (zbus), connected per question set.
pub struct ZbusSession;

async fn dbus() -> zbus::Result<(zbus::Connection, zbus::fdo::DBusProxy<'static>)> {
    let c = zbus::Connection::session().await?;
    let p = zbus::fdo::DBusProxy::new(&c).await?;
    Ok((c, p))
}

async fn owner(name: &str) -> zbus::Result<Option<(zbus::Connection, String, u32)>> {
    let (c, p) = dbus().await?;
    let bus: zbus::names::BusName = name.try_into()?;
    if !p.name_has_owner(bus.clone()).await? {
        return Ok(None);
    }
    let unique = p.get_name_owner(bus).await?;
    let pid = p
        .get_connection_unix_process_id(unique.clone().into())
        .await?;
    Ok(Some((c, unique.to_string(), pid)))
}

impl SessionBus for ZbusSession {
    fn owner_pid<'a>(&'a self, name: &'a str) -> BoxFut<'a, Option<u32>> {
        Box::pin(async move { owner(name).await.ok().flatten().map(|(_, _, p)| p) })
    }

    fn activatable<'a>(&'a self, name: &'a str) -> BoxFut<'a, bool> {
        Box::pin(async move {
            let Ok((_, p)) = dbus().await else {
                return false;
            };
            p.list_activatable_names()
                .await
                .is_ok_and(|ns| ns.iter().any(|n| n.as_str() == name))
        })
    }

    fn keyring_locked(&self) -> BoxFut<'_, Option<bool>> {
        Box::pin(async move {
            let (c, unique, _) = owner(SECRETS).await.ok()??;
            let proxy = zbus::proxy::Builder::<zbus::Proxy>::new(&c)
                .destination(unique)
                .path("/org/freedesktop/secrets/aliases/default")
                .interface("org.freedesktop.Secret.Collection")
                .cache_properties(zbus::proxy::CacheProperties::No)
                .build()
                .await
                .ok()?;
            proxy.get_property::<bool>("Locked").await.ok()
        })
    }
}
