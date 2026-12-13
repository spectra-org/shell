//! The fprintd adapter for Settings › Fingerprints: the default reader, its fingers,
//! a claim, an enroll and deletes. Calls that may show a polkit prompt
//! (claim, enroll, delete) wait up to `PROMPT_WAIT`, the others `CALL_WAIT`.

use std::future::Future;
use std::time::Duration;

use spectra_fprintd::{DeviceProxy, EnrollStatusStream, Failure, ManagerProxy};

pub const CALL_WAIT: Duration = Duration::from_secs(10);
pub const PROMPT_WAIT: Duration = Duration::from_secs(120);

/// A call with a time limit; a timeout is an ordinary failure.
pub async fn within<T>(
    wait: Duration,
    f: impl Future<Output = zbus::Result<T>>,
) -> zbus::Result<T> {
    spectra_core::rt::time::timeout(wait, f)
        .await
        .unwrap_or_else(|_| Err(zbus::Error::Failure("fprintd did not answer".into())))
}

pub struct Reader {
    device: DeviceProxy<'static>,
    claimed: bool,
}

impl Reader {
    /// The default reader on `conn`.
    pub async fn open(conn: &zbus::Connection) -> zbus::Result<Reader> {
        let manager = within(CALL_WAIT, ManagerProxy::new(conn)).await?;
        let path = within(CALL_WAIT, manager.get_default_device()).await?;
        let device = DeviceProxy::builder(conn)
            .path(path)
            .cache_properties(zbus::proxy::CacheProperties::No)
            .build()
            .await?;
        Ok(Reader {
            device,
            claimed: false,
        })
    }

    /// Its name and scan type (`press` when fprintd doesn't say).
    pub async fn about(&self) -> (String, String) {
        let name = within(CALL_WAIT, self.device.name())
            .await
            .unwrap_or_default();
        let scan = within(CALL_WAIT, self.device.scan_type())
            .await
            .unwrap_or_else(|_| "press".into());
        (name, scan)
    }

    /// This user's fingers (none: empty).
    pub async fn fingers(&self) -> zbus::Result<Vec<String>> {
        match within(CALL_WAIT, self.device.list_enrolled_fingers("")).await {
            Err(e) if spectra_fprintd::failure(&e) == Failure::NoFingers => Ok(Vec::new()),
            r => r,
        }
    }

    pub async fn claim(&mut self) -> zbus::Result<()> {
        if !self.claimed {
            within(PROMPT_WAIT, self.device.claim("")).await?;
            self.claimed = true;
        }
        Ok(())
    }

    /// Never fails: a failed release is logged (fprintd also drops the
    /// claim when this connection goes).
    pub async fn release(&mut self) {
        if !std::mem::take(&mut self.claimed) {
            return;
        }
        if let Err(e) = within(CALL_WAIT, self.device.release()).await {
            eprintln!("fingerprint: release: {e}");
        }
    }

    pub fn claimed(&self) -> bool {
        self.claimed
    }

    /// `num-enroll-stages` (claimed; 0 when unknown).
    pub async fn stages(&self) -> u32 {
        within(CALL_WAIT, self.device.num_enroll_stages())
            .await
            .ok()
            .and_then(|n| u32::try_from(n).ok())
            .unwrap_or(0)
    }

    /// The reader's `EnrollStatus` signals, from before `enroll` is called.
    pub async fn statuses(&self) -> zbus::Result<EnrollStatusStream> {
        within(CALL_WAIT, self.device.receive_enroll_status()).await
    }

    pub async fn enroll(&self, finger: &str) -> zbus::Result<()> {
        within(PROMPT_WAIT, self.device.enroll_start(finger)).await
    }

    pub async fn enroll_stop(&self) {
        if let Err(e) = within(CALL_WAIT, self.device.enroll_stop()).await {
            eprintln!("fingerprint: enroll stop: {e}");
        }
    }

    pub async fn delete(&self, finger: Option<&str>) -> zbus::Result<()> {
        match finger {
            Some(f) => within(PROMPT_WAIT, self.device.delete_enrolled_finger(f)).await,
            None => within(PROMPT_WAIT, self.device.delete_enrolled_fingers2()).await,
        }
    }
}
