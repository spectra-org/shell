//! fprintd adapter (`net.reactivated.Fprint`, system bus; the proxies are
//! spectra-fprintd's): the default reader and this user's enrolled fingers,
//! read-only, the readers' signals and fprintd's comings and goings. Both
//! calls need only the `verify` polkit action, which an active local session
//! has without a prompt. Tested against spectra-fprintd's fake on a private
//! bus (`*_on`); the real functions only pick the system bus.

use spectra_core::rt::stream::StreamExt;
use spectra_core::rt::sync::mpsc;
use spectra_fprintd::{DEVICE, DEVICES, DeviceProxy, Failure, ManagerProxy, SERVICE};

use super::{Probe, Reading};

/// Asks fprintd on the system bus.
pub async fn probe() -> Probe {
    match zbus::Connection::system().await {
        Ok(conn) => probe_on(&conn).await,
        Err(e) => answer(Err(e)),
    }
}

/// Asks fprintd on `conn`: the default reader each time (a re-plugged
/// reader gets a new path), then its fingers.
pub async fn probe_on(conn: &zbus::Connection) -> Probe {
    answer(ask(conn).await)
}

fn answer(r: zbus::Result<Probe>) -> Probe {
    match r {
        Ok(p) => p,
        Err(e) => {
            let p = classify(&e);
            if p == Probe::Failed {
                eprintln!("lock: fprintd: {e}; the lock tries the finger anyway");
            }
            p
        }
    }
}

async fn ask(conn: &zbus::Connection) -> zbus::Result<Probe> {
    let manager = ManagerProxy::new(conn).await?;
    let path = manager.get_default_device().await?;
    let device = DeviceProxy::builder(conn)
        .path(path)
        .cache_properties(zbus::proxy::CacheProperties::No)
        .build()
        .await?;
    let fingers = device.list_enrolled_fingers("").await?;
    Ok(if fingers.is_empty() {
        Probe::NoFinger
    } else {
        Probe::Ready
    })
}

fn classify(e: &zbus::Error) -> Probe {
    probe_of(spectra_fprintd::failure(e))
}

/// A D-Bus error name as fprintd (or the bus) sends it.
pub fn classify_name(name: &str) -> Probe {
    probe_of(spectra_fprintd::failure_name(name))
}

fn probe_of(f: Failure) -> Probe {
    match f {
        Failure::NoService | Failure::NoReader => Probe::NoReader,
        Failure::NoFingers => Probe::NoFinger,
        Failure::Busy | Failure::Denied | Failure::Other => Probe::Failed,
    }
}

/// What a `VerifyStatus` result means here (`None`: nothing for the lock).
pub fn reading_of(result: &str) -> Option<Reading> {
    match result {
        "verify-no-match" => Some(Reading::NoMatch),
        "verify-disconnected" | "verify-unknown-error" => Some(Reading::Lost),
        _ => None,
    }
}

/// Follows every reader's `finger-present` and `VerifyStatus` on the
/// system bus. `None` without a system bus.
pub async fn watch() -> Option<mpsc::Receiver<Reading>> {
    watch_on(&zbus::Connection::system().await.ok()?).await
}

/// The same on `conn`. Matched by path namespace, so a reader at a new
/// path and a restarted fprintd are followed too.
pub async fn watch_on(conn: &zbus::Connection) -> Option<mpsc::Receiver<Reading>> {
    let rule = |b: zbus::match_rule::Builder<'static>| b.build().ok();
    let props = rule(
        zbus::MatchRule::builder()
            .msg_type(zbus::message::Type::Signal)
            .path_namespace(DEVICES)
            .interface("org.freedesktop.DBus.Properties")
            .member("PropertiesChanged")
            .arg(0, DEVICE),
    )?;
    let status = rule(
        zbus::MatchRule::builder()
            .msg_type(zbus::message::Type::Signal)
            .path_namespace(DEVICES)
            .interface(DEVICE)
            .member("VerifyStatus"),
    )?;
    let mut props = zbus::MessageStream::for_match_rule(props, conn, None)
        .await
        .ok()?;
    let mut status = zbus::MessageStream::for_match_rule(status, conn, None)
        .await
        .ok()?;
    let (tx, rx) = mpsc::channel(8);
    let tx2 = tx.clone();
    spectra_core::rt::spawn(async move {
        while let Some(Ok(m)) = props.next().await {
            let Ok((_, changed, _)) = m.body().deserialize::<(
                String,
                std::collections::HashMap<String, zbus::OwnedVariant>,
                Vec<String>,
            )>() else {
                continue;
            };
            if let Some(v) = changed.get("finger-present")
                && let Ok(p) = bool::try_from(v)
                && tx.send(Reading::Present(p)).await.is_err()
            {
                break;
            }
        }
    });
    spectra_core::rt::spawn(async move {
        while let Some(Ok(m)) = status.next().await {
            let Ok((result, _done)) = m.body().deserialize::<(String, bool)>() else {
                continue;
            };
            if let Some(r) = reading_of(&result)
                && tx2.send(r).await.is_err()
            {
                break;
            }
        }
    });
    Some(rx)
}

/// fprintd's bus name on the system bus: true each time it gets an owner
/// (started, restarted), false when it leaves. `None` without a system bus.
pub async fn presence() -> Option<mpsc::Receiver<bool>> {
    presence_on(&zbus::Connection::system().await.ok()?).await
}

/// The same on `conn`.
pub async fn presence_on(conn: &zbus::Connection) -> Option<mpsc::Receiver<bool>> {
    let dbus = zbus::fdo::DBusProxy::new(conn).await.ok()?;
    let mut changes = dbus
        .receive_name_owner_changed_with_args(&[(0, SERVICE)])
        .await
        .ok()?;
    let (tx, rx) = mpsc::channel(4);
    spectra_core::rt::spawn(async move {
        while let Some(c) = changes.next().await {
            let Ok(args) = c.args() else { continue };
            if tx.send(args.new_owner().is_some()).await.is_err() {
                break;
            }
        }
    });
    Some(rx)
}
