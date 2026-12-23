//! A QML plugin's `run(argv)` and `stream(argv)`: run by the daemon
//! through the `Spawner` (its process group, its timeout, the plugin's
//! log), the output sent back to the asking client only.

use std::sync::Arc;
use std::time::Duration;

use spectra_core::model::{PluginCall, PluginOut};
use spectra_core::protocol::ServerMsg;
use spectra_core::rt::time::timeout;

use crate::log::PluginLog;
use crate::ports::spawn::{Out, Proc, Spawner};

/// The longest a `run` may take.
pub const RUN_TIMEOUT: Duration = Duration::from_secs(30);
/// The lines a `run` keeps (the rest are dropped, and said so in the log).
pub const RUN_LINES: usize = 1000;

/// `argv` as one `sh -c` line, each word quoted (a leading `~/` stays the
/// home).
pub fn quote(argv: &[String]) -> String {
    let words: Vec<String> = argv.iter().map(|a| crate::program::sh_word(a)).collect();
    format!("exec {}", words.join(" "))
}

fn out(
    c: &PluginCall,
    lines: Vec<String>,
    done: bool,
    code: Option<i32>,
    error: Option<String>,
) -> ServerMsg {
    ServerMsg::PluginOut(PluginOut {
        name: c.name.clone(),
        id: c.id,
        lines,
        done,
        code,
        error,
    })
}

fn start(spawner: &Arc<dyn Spawner>, c: &PluginCall, log: &PluginLog) -> Option<Box<dyn Proc>> {
    let env = [("SPECTRA_PLUGIN".to_string(), c.name.clone())];
    let p = if c.argv.is_empty() {
        Err(std::io::Error::other("no command"))
    } else {
        spawner.shell(&quote(&c.argv), &env)
    };
    match p {
        Ok(p) => Some(p),
        Err(e) => {
            log.line(&format!(
                "{}: can't start: {e}",
                c.argv.first().map_or("", |s| s)
            ));
            let _ = c
                .reply
                .0
                .send(out(c, vec![], true, None, Some(e.to_string())));
            None
        }
    }
}

fn ended(c: &PluginCall, code: Option<i32>, log: &PluginLog) {
    match code {
        Some(0) => {}
        Some(n) => log.line(&format!("{}: exit {n}", c.argv[0])),
        None => log.line(&format!("{}: killed by a signal", c.argv[0])),
    }
}

/// `run`: its stdout (up to `RUN_LINES`) and exit code, in one message.
pub async fn run(spawner: Arc<dyn Spawner>, c: PluginCall, log: PluginLog) {
    let Some(mut p) = start(&spawner, &c, &log) else {
        return;
    };
    let mut lines = Vec::new();
    let mut dropped = 0usize;
    let got = timeout(RUN_TIMEOUT, async {
        loop {
            match p.next().await {
                Out::Stdout(l) if lines.len() < RUN_LINES => lines.push(l),
                Out::Stdout(_) => dropped += 1,
                Out::Stderr(l) => log.line(&l),
                Out::Exit(code) => return code,
            }
        }
    })
    .await;
    if dropped > 0 {
        log.line(&format!(
            "{}: {dropped} lines past {RUN_LINES} dropped",
            c.argv[0]
        ));
    }
    let msg = match got {
        Ok(code) => {
            ended(&c, code, &log);
            out(&c, lines, true, code, None)
        }
        Err(_) => {
            let e = format!("took over {} s; killed", RUN_TIMEOUT.as_secs());
            log.line(&format!("{}: {e}", c.argv[0]));
            out(&c, lines, true, None, Some(e))
        }
    };
    let _ = c.reply.0.send(msg);
}

/// `stream`: a message per stdout line until it exits (then its code) or
/// the client is gone (then it is killed).
pub async fn stream(spawner: Arc<dyn Spawner>, c: PluginCall, log: PluginLog) {
    let Some(mut p) = start(&spawner, &c, &log) else {
        return;
    };
    loop {
        match p.next().await {
            Out::Stdout(l) => {
                if c.reply.0.send(out(&c, vec![l], false, None, None)).is_err() {
                    return;
                }
            }
            Out::Stderr(l) => log.line(&l),
            Out::Exit(code) => {
                ended(&c, code, &log);
                let _ = c.reply.0.send(out(&c, vec![], true, code, None));
                return;
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn quotes_every_word() {
        let q = quote(&["nmcli".into(), "-t".into(), "it's; rm -rf ~".into()]);
        assert_eq!(q, r"exec nmcli -t 'it'\''s; rm -rf ~'");
    }

    #[test]
    fn a_leading_tilde_stays_for_the_shell() {
        let q = quote(&[
            "~/bin/x".into(),
            "~".into(),
            "a~/b".into(),
            "~/my notes".into(),
        ]);
        assert_eq!(q, r"exec ~/bin/x ~ 'a~/b' ~/'my notes'");
    }
}
