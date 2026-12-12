//! `spectra fingerprint` (171, 178): opens Settings › Fingerprints (at a
//! finger's scan with `enroll <finger>`); `list` prints the fingers.

use std::path::Path;
use std::time::Duration;

use clap::Subcommand;
use serde_json::{Value, json};
use spectra_core::rt::io::AsyncWriteExt;
use spectra_core::rt::time::timeout;

use super::{connect, next_state};

#[derive(Subcommand)]
pub enum FingerprintCmd {
    /// Open Settings › Fingerprints at the scan of this finger.
    Enroll {
        /// fprintd's name, e.g. right-index-finger (none: the list).
        #[arg(value_parser = clap::builder::PossibleValuesParser::new(spectra_fprintd::FINGERS))]
        finger: Option<String>,
    },
    /// Print the enrolled fingers and when Spectra added them.
    List,
}

pub async fn run(path: &Path, cmd: Option<FingerprintCmd>) -> anyhow::Result<()> {
    match cmd {
        None => open(path, json!({"type": "fingerprint", "op": "open"})).await,
        Some(FingerprintCmd::Enroll { finger }) => {
            open(
                path,
                json!({"type": "fingerprint", "op": "open", "finger": finger}),
            )
            .await
        }
        Some(FingerprintCmd::List) => list(path).await,
    }
}

/// Sends `msg` (it opens Settings › Fingerprints) only when the page is
/// there: with `[fingerprint] enable` and a reader.
pub(crate) async fn open(path: &Path, msg: Value) -> anyhow::Result<()> {
    let (mut lines, mut w) = connect(path).await?;
    let state: Value = serde_json::from_str(&next_state(&mut lines).await?)?;
    reader_check(&state)?;
    w.write_all(format!("{msg}\n").as_bytes()).await?;
    w.flush().await?;
    Ok(())
}

/// The page exists only with the feature on and a reader fprintd sees
/// (the daemon asks at start).
fn reader_check(state: &Value) -> anyhow::Result<()> {
    let f = &state["fingerprint"];
    if f["enable"] != true {
        anyhow::bail!("Fingerprints are off ([fingerprint] enable)");
    }
    if f["reader"] != "ready" {
        anyhow::bail!("no fingerprint reader");
    }
    Ok(())
}

/// Asks for a refresh and waits for the answer (`rev` moves).
async fn list(path: &Path) -> anyhow::Result<()> {
    let (mut lines, mut w) = connect(path).await?;
    let first: Value = serde_json::from_str(&next_state(&mut lines).await?)?;
    if first["fingerprint"]["enable"] != true {
        anyhow::bail!("Fingerprints are off ([fingerprint] enable)");
    }
    let rev = first["fingerprint"]["rev"].as_u64().unwrap_or(0);
    let msg = json!({"type": "fingerprint", "op": "refresh"});
    w.write_all(format!("{msg}\n").as_bytes()).await?;
    w.flush().await?;
    let wait = async {
        loop {
            let s: Value = serde_json::from_str(&next_state(&mut lines).await?)?;
            if s["fingerprint"]["rev"].as_u64().unwrap_or(0) != rev {
                return anyhow::Ok(s);
            }
        }
    };
    let s = timeout(Duration::from_secs(15), wait)
        .await
        .map_err(|_| anyhow::anyhow!("fprintd did not answer"))??;
    print!("{}", render(&s["fingerprint"])?);
    Ok(())
}

fn render(f: &Value) -> anyhow::Result<String> {
    match f["reader"].as_str() {
        Some("ready") => {}
        Some("no-fprintd") => anyhow::bail!("fprintd is not running (services.fprintd.enable)"),
        Some("none") => anyhow::bail!("fprintd sees no reader"),
        _ => anyhow::bail!("fprintd could not be asked"),
    }
    let mut out = format!("{}\n", f["device"].as_str().unwrap_or("reader"));
    let fingers = f["fingers"].as_array().map(Vec::as_slice).unwrap_or(&[]);
    if fingers.is_empty() {
        out.push_str("  no fingers\n");
    }
    for x in fingers {
        let name = x["finger"].as_str().unwrap_or("?");
        match x["added"].as_u64() {
            Some(t) => out.push_str(&format!("  {name}  added {}\n", day(t))),
            None => out.push_str(&format!("  {name}\n")),
        }
    }
    Ok(out)
}

/// `YYYY-MM-DD` (UTC) of unix seconds.
fn day(t: u64) -> String {
    // Civil from days (H. Hinnant's algorithm).
    let z = (t / 86_400) as i64 + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    let y = yoe + era * 400 + i64::from(m <= 2);
    format!("{y:04}-{m:02}-{d:02}")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn days() {
        assert_eq!(day(0), "1970-01-01");
        assert_eq!(day(1_765_300_000), "2025-12-09");
        assert_eq!(day(951_782_400), "2000-02-29");
    }

    #[test]
    fn the_page_needs_a_reader() {
        let st = |enable: bool, reader: &str| json!({"fingerprint": {"enable": enable, "reader": reader}});
        assert!(reader_check(&st(true, "ready")).is_ok());
        for s in [
            st(true, "none"),
            st(true, "no-fprintd"),
            st(true, "unknown"),
            st(false, "ready"),
            json!({}),
        ] {
            let e = reader_check(&s).unwrap_err().to_string();
            assert!(
                e.contains("no fingerprint reader") || e.contains("[fingerprint] enable"),
                "{e}"
            );
        }
    }

    #[test]
    fn renders_fingers_and_errors() {
        let f = json!({"reader": "ready", "device": "Synaptics", "fingers": [
            {"finger": "right-thumb", "added": 0}, {"finger": "left-thumb", "added": null}]});
        assert_eq!(
            render(&f).unwrap(),
            "Synaptics\n  right-thumb  added 1970-01-01\n  left-thumb\n"
        );
        let e = render(&json!({"reader": "no-fprintd"})).unwrap_err();
        assert!(e.to_string().contains("fprintd"), "{e}");
    }
}
