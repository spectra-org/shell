//! logind: the lid (LidClosed). A machine without a lid reads false.

use spectra_core::rt::stream::StreamExt;
use spectra_core::rt::sync::mpsc::UnboundedSender;

use super::props::{Object, bool_of};
use crate::port::{Action, Update};

const NAME: &str = "org.freedesktop.login1";

pub async fn watch(conn: zbus::Connection, tx: UnboundedSender<Update>) {
    if let Err(e) = follow(&conn, &tx).await {
        eprintln!("power: logind: {e}; no lid");
        let _ = tx.send(Update::Lid(None));
    }
}

/// `interactive`: polkit may ask, as `systemctl` does.
pub async fn act(conn: &zbus::Connection, action: Action) -> anyhow::Result<()> {
    let method = match action {
        Action::Suspend => "Suspend",
        Action::Hibernate => "Hibernate",
        Action::PowerOff => "PowerOff",
        Action::Reboot => "Reboot",
    };
    conn.call_method(
        Some(NAME),
        "/org/freedesktop/login1",
        Some("org.freedesktop.login1.Manager"),
        method,
        &(true,),
    )
    .await?;
    Ok(())
}

async fn follow(conn: &zbus::Connection, tx: &UnboundedSender<Update>) -> anyhow::Result<()> {
    if !super::present(conn, NAME).await? {
        eprintln!("power: no logind on the system bus; no lid");
        return Ok(());
    }
    let obj = Object::new(
        conn,
        NAME,
        "/org/freedesktop/login1",
        "org.freedesktop.login1.Manager",
    )
    .await?;
    let mut changes = obj.changes().await?;
    loop {
        let closed = bool_of(&obj.all().await?, "LidClosed");
        if tx.send(Update::Lid(Some(closed))).is_err() {
            return Ok(());
        }
        if changes.next().await.is_none() {
            anyhow::bail!("logind's signals ended");
        }
    }
}
