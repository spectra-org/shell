//! Port and adapter for the session bus questions the checks ask. Only
//! name-owner queries and the activatable list (never a call that
//! D-Bus-activates a service); the keyring is asked only through an owner
//! already running, addressed by its unique name.

use crate::units::BoxFut;

/// The default collection as the running Secret Service reports it.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum Keyring {
    Unlocked,
    Locked,
    /// `ReadAlias("default")` answered "/": no default collection.
    NoDefault,
    /// No running owner, or a call failed: nothing is claimed.
    #[default]
    Unknown,
}

pub trait SessionBus: Send + Sync {
    /// The pid of `name`'s owner; `None`: no owner (or no bus).
    fn owner_pid<'a>(&'a self, name: &'a str) -> BoxFut<'a, Option<u32>>;
    /// `name` would start on demand.
    fn activatable<'a>(&'a self, name: &'a str) -> BoxFut<'a, bool>;
    /// The running Secret Service's default collection.
    fn keyring(&self) -> BoxFut<'_, Keyring>;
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

async fn proxy(
    c: &zbus::Connection,
    unique: &str,
    path: &str,
    interface: &'static str,
) -> Option<zbus::Proxy<'static>> {
    zbus::proxy::Builder::<zbus::Proxy>::new(c)
        .destination(unique.to_string())
        .path(path.to_string())
        .interface(interface)
        .cache_properties(zbus::proxy::CacheProperties::No)
        .build()
        .await
        .ok()
}

async fn keyring() -> Option<Keyring> {
    let (c, unique, _) = owner(SECRETS).await.ok()??;
    let service = proxy(
        &c,
        &unique,
        "/org/freedesktop/secrets",
        "org.freedesktop.Secret.Service",
    )
    .await?;
    let path: zbus::OwnedObjectPath = service.call("ReadAlias", &("default",)).await.ok()?;
    if path.as_str() == "/" {
        return Some(Keyring::NoDefault);
    }
    let collection = proxy(
        &c,
        &unique,
        path.as_str(),
        "org.freedesktop.Secret.Collection",
    )
    .await?;
    let locked: bool = collection.get_property("Locked").await.ok()?;
    Some(if locked {
        Keyring::Locked
    } else {
        Keyring::Unlocked
    })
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

    fn keyring(&self) -> BoxFut<'_, Keyring> {
        Box::pin(async move { keyring().await.unwrap_or(Keyring::Unknown) })
    }
}

/// Who provides the Secret Service, by its owner's process name (`comm`:
/// 15 bytes, and Nix wrappers make it `.<name>-wrapped`, e.g.
/// `.gnome-keyring-`); an unknown name is shown as it is.
pub fn provider(comm: &str) -> String {
    let n = comm.trim_start_matches('.');
    let n = n.split("-wrap").next().unwrap_or(n);
    if n.starts_with("gnome-keyring") {
        GNOME_KEYRING.into()
    } else if n.eq_ignore_ascii_case("keepassxc") {
        "KeePassXC".into()
    } else if n.starts_with("kwalletd") || n == "ksecretd" {
        "KWallet".into()
    } else if n.starts_with("oo7-daemon") {
        "oo7".into()
    } else {
        n.into()
    }
}

pub const GNOME_KEYRING: &str = "GNOME Keyring";
