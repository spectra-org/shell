//! fprintd adapter (`net.reactivated.Fprint`, system bus; the proxies are
//! spectra-fprintd's): the default reader and this user's enrolled fingers,
//! read-only. Both calls need only the `verify` polkit action, which an
//! active local session has without a prompt. Needs the real system bus,
//! so it has no unit test; the error mapping is tested.

use spectra_core::rt::stream::StreamExt;
use spectra_core::rt::sync::mpsc;
use spectra_fprintd::{DEVICE, DEVICES, DeviceProxy, Failure, ManagerProxy};

use super::{Probe, Reading};

/// Asks fprintd on the system bus.
pub async fn probe() -> Probe {
    match ask().await {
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

async fn ask() -> zbus::Result<Probe> {
    let conn = zbus::Connection::system().await?;
    let manager = ManagerProxy::new(&conn).await?;
    let path = manager.get_default_device().await?;
    let device = DeviceProxy::builder(&conn)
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

/// Follows every reader's `finger-present` and `VerifyStatus` on the
/// system bus. `None` without a system bus.
pub async fn watch() -> Option<mpsc::Receiver<Reading>> {
    let conn = zbus::Connection::system().await.ok()?;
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
    let mut props = zbus::MessageStream::for_match_rule(props, &conn, None)
        .await
        .ok()?;
    let mut status = zbus::MessageStream::for_match_rule(status, &conn, None)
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
            if result == "verify-no-match" && tx2.send(Reading::NoMatch).await.is_err() {
                break;
            }
        }
    });
    Some(rx)
}
