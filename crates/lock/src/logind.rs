//! logind sleep adapter: holds a delay inhibitor on sleep and forwards
//! `PrepareForSleep`. Needs the real system bus, so it has no unit test; the
//! decisions live in the lock loop.

use spectra_core::rt::stream::StreamExt;
use spectra_core::rt::sync::mpsc;
use zbus::OwnedFd;

use crate::{Sleep, SleepCmd};

#[zbus::proxy(
    interface = "org.freedesktop.login1.Manager",
    default_service = "org.freedesktop.login1",
    default_path = "/org/freedesktop/login1"
)]
trait Manager {
    fn inhibit(&self, what: &str, who: &str, why: &str, mode: &str) -> zbus::Result<OwnedFd>;

    fn can_hibernate(&self) -> zbus::Result<String>;

    fn can_reboot_to_firmware_setup(&self) -> zbus::Result<String>;

    #[zbus(signal)]
    fn prepare_for_sleep(&self, start: bool) -> zbus::Result<()>;
}

async fn take(proxy: &ManagerProxy<'_>) -> zbus::Result<OwnedFd> {
    proxy
        .inhibit("sleep", "spectra", "Lock the screen before sleep", "delay")
        .await
}

/// What logind allows (for the launcher's power rows), read-only:
/// (hibernate, reboot to firmware setup); "yes" or "challenge" count.
pub async fn power_caps() -> anyhow::Result<(bool, bool)> {
    let conn = zbus::Connection::system().await?;
    let proxy = ManagerProxy::new(&conn).await?;
    let ok = |s: zbus::Result<String>| s.is_ok_and(|s| s == "yes" || s == "challenge");
    Ok((
        ok(proxy.can_hibernate().await),
        ok(proxy.can_reboot_to_firmware_setup().await),
    ))
}

/// Connects to the system bus and takes the first delay inhibitor.
pub async fn connect() -> anyhow::Result<Sleep> {
    let conn = zbus::Connection::system().await?;
    let proxy = ManagerProxy::new(&conn).await?;
    let mut stream = proxy.receive_prepare_for_sleep().await?;
    let mut fd = Some(take(&proxy).await?);

    let (sig_tx, signals) = mpsc::channel(8);
    let (cmds, mut cmd_rx) = mpsc::channel::<SleepCmd>(8);

    // Forwarding is its own task: it may wait on a full `signals` channel, and
    // that must never stop the command loop below (else both channels could
    // fill, deadlock, and a stalled lock loop would hold sleep).
    spectra_core::rt::spawn(async move {
        while let Some(s) = stream.next().await {
            let Ok(args) = s.args() else { continue };
            if sig_tx.send(args.start).await.is_err() {
                break;
            }
        }
    });

    spectra_core::rt::spawn(async move {
        while let Some(cmd) = cmd_rx.recv().await {
            match cmd {
                // Dropping the fd releases the inhibitor.
                SleepCmd::Release => fd = None,
                SleepCmd::Inhibit if fd.is_none() => match take(&proxy).await {
                    Ok(f) => fd = Some(f),
                    Err(e) => eprintln!("lock: could not take sleep inhibitor: {e}"),
                },
                SleepCmd::Inhibit => {}
            }
        }
    });

    Ok(Sleep { signals, cmds })
}

#[zbus::proxy(
    interface = "org.freedesktop.login1.Manager",
    default_service = "org.freedesktop.login1",
    default_path = "/org/freedesktop/login1"
)]
trait Lid {
    #[zbus(property)]
    fn lid_closed(&self) -> zbus::Result<bool>;
}

/// The lid: closed or not now, then each change (for the lock's finger;
/// a desktop says open). `None` without logind.
pub async fn lid() -> Option<mpsc::Receiver<bool>> {
    let conn = zbus::Connection::system().await.ok()?;
    let proxy = LidProxy::new(&conn).await.ok()?;
    let now = proxy.lid_closed().await.ok()?;
    let mut changes = proxy.receive_lid_closed_changed().await;
    let (tx, rx) = mpsc::channel(4);
    let _ = tx.send(now).await;
    spectra_core::rt::spawn(async move {
        while let Some(c) = changes.next().await {
            let Ok(closed) = c.get().await else { continue };
            if tx.send(closed).await.is_err() {
                break;
            }
        }
    });
    Some(rx)
}

/// `PrepareForSleep` alone (true: going to sleep, false: back), for the
/// lock's finger; no inhibitor. `None` without logind.
pub async fn sleeping() -> Option<mpsc::Receiver<bool>> {
    let conn = zbus::Connection::system().await.ok()?;
    let proxy = ManagerProxy::new(&conn).await.ok()?;
    let mut stream = proxy.receive_prepare_for_sleep().await.ok()?;
    let (tx, rx) = mpsc::channel(4);
    spectra_core::rt::spawn(async move {
        while let Some(s) = stream.next().await {
            let Ok(args) = s.args() else { continue };
            if tx.send(args.start).await.is_err() {
                break;
            }
        }
    });
    Some(rx)
}
