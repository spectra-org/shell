//! The `spectra` command line: the dispatch here; in `cli/` the commands
//! (`args`), the daemon connection (`client`) and one file per command group.

mod apps;
mod args;
mod brightness;
mod capture;
mod client;
mod config;
mod daemon;
mod displays;
mod fingerprint;
mod game;
mod graph;
mod monitors;
mod notifications;
mod plugins;
mod privacy;
mod radios;
mod rules;
mod wallpaper;
mod welcome;

pub use args::Args;
use args::{Cmd, SettingArg};
use client::send;
pub(crate) use client::{connect, next_state};
pub use client::{mode, status};

pub async fn run(args: Args) -> anyhow::Result<()> {
    match args.cmd {
        Cmd::Config { cmd } => return config::run(cmd),
        Cmd::Rules { cmd } if !matches!(cmd, rules::RulesCmd::Explain { .. }) => {
            return rules::run_offline(cmd);
        }
        Cmd::Plugin {
            cmd:
                plugins::PluginCmd::Check {
                    dir,
                    unsafe_imports,
                    settings,
                },
        } => return plugins::check(&dir, unsafe_imports, settings.as_deref()),
        Cmd::Plugin {
            cmd: plugins::PluginCmd::Schema,
        } => return plugins::schema(),
        // Needs no daemon: it waits on systemd.
        Cmd::AfterUnlock { cmd } => return welcome::after_unlock(cmd).await,
        _ => {}
    }
    let path = crate::server::socket_path()?;
    match args.cmd {
        Cmd::Status => status(&path).await,
        Cmd::Mode { mode, setting } => {
            let s = match setting {
                SettingArg::On => "on",
                SettingArg::Off => "off",
                SettingArg::Auto => "auto",
            };
            self::mode(&path, mode.name(), s).await
        }
        Cmd::History => notifications::history(&path).await,
        Cmd::Clear => notifications::clear(&path).await,
        Cmd::Delete { id } => notifications::delete(&path, id).await,
        Cmd::Dnd { set } => notifications::dnd(&path, set).await,
        Cmd::Wallpaper { cmd } => wallpaper::run(&path, cmd).await,
        Cmd::Lock { wait } => capture::lock(&path, wait).await,
        Cmd::Record {
            region,
            sound,
            clipboard,
            pause,
        } => capture::record(&path, region, sound, clipboard, pause).await,
        Cmd::Brightness { cmd } => brightness::run(&path, cmd).await,
        Cmd::Displays { cmd } => displays::run(&path, cmd).await,
        Cmd::Monitors { cmd } => monitors::run(&path, cmd).await,
        Cmd::Airplane { state } => radios::airplane(&path, state).await,
        Cmd::Game { cmd } => game::run(&path, cmd).await,
        Cmd::Fingerprint { cmd } => fingerprint::run(&path, cmd).await,
        Cmd::Music { args } => apps::exec(apps::music(), args),
        Cmd::Home { args } => apps::exec(apps::home(), args),
        Cmd::Calendar { args } => apps::exec(apps::calendar(), args),
        Cmd::Config { .. } => unreachable!("handled before the socket"),
        Cmd::Rules {
            cmd: rules::RulesCmd::Explain { name, json },
        } => rules::explain(&path, name, json).await,
        Cmd::Rules { .. } => unreachable!("handled before the socket"),
        Cmd::Privacy { cmd, json } => privacy::run(&path, cmd, json).await,
        Cmd::Graph { cmd, json } => graph::run(&path, cmd, json).await,
        Cmd::Plugin { cmd } => plugins::run(&path, cmd).await,
        Cmd::Settings { page } => {
            let msg = serde_json::json!({"type": "settings", "page": page});
            if page.as_deref() == Some("fingerprints") {
                fingerprint::open(&path, msg).await
            } else {
                send(&path, msg).await
            }
        }
        Cmd::Welcome { cmd } => welcome::run(&path, cmd).await,
        Cmd::AfterUnlock { .. } => unreachable!("handled before the socket"),
        Cmd::Daemon => daemon::run(path, daemon::signal_shutdown()?).await,
        Cmd::Shell {
            detach,
            qs,
            shell_dir,
        } => daemon::shell(path, detach, qs, shell_dir).await,
    }
}

/// User-visible error text: `spectra: <msg>`, without doubling the prefix.
pub fn format_error(e: &anyhow::Error) -> String {
    let msg = format!("{e:#}");
    if msg.starts_with("spectra ") {
        msg
    } else {
        format!("spectra: {msg}")
    }
}

#[cfg(test)]
mod tests;
