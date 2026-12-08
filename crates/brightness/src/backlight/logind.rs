//! logind's Session.SetBrightness on the caller's own session (`auto`):
//! logind checks the session is active and writes the sysfs file itself.

use std::io;
use std::sync::{Arc, Mutex};
use std::time::Duration;

use spectra_core::rt::time::timeout;

use super::Setter;

const LIMIT: Duration = Duration::from_secs(3);

async fn call(conn: &zbus::Connection, class: &str, dev: &str, value: u32) -> zbus::Result<()> {
    conn.call_method(
        Some("org.freedesktop.login1"),
        "/org/freedesktop/login1/session/auto",
        Some("org.freedesktop.login1.Session"),
        "SetBrightness",
        &(class, dev, value),
    )
    .await?;
    Ok(())
}

/// One system-bus connection, made on the first write and kept.
pub fn setter() -> Setter {
    let conn: Arc<Mutex<Option<zbus::Connection>>> = Arc::default();
    Arc::new(move |class, dev, value| {
        let conn = conn.clone();
        Box::pin(async move {
            let job = async {
                let c = conn.lock().unwrap().clone();
                let c = match c {
                    Some(c) => c,
                    None => {
                        let c = zbus::Connection::system().await?;
                        *conn.lock().unwrap() = Some(c.clone());
                        c
                    }
                };
                call(&c, class, &dev, value).await
            };
            match timeout(LIMIT, job).await {
                Ok(r) => r.map_err(io::Error::other),
                Err(_) => Err(io::Error::new(io::ErrorKind::TimedOut, "logind timed out")),
            }
        })
    })
}
