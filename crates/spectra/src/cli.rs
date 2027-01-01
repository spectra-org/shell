//! The `spectra` command line: the commands and their dispatch here, one
//! file per command group in `cli/`, the daemon connection they share.

use std::path::{Path, PathBuf};
use std::time::Duration;

use clap::{Parser, Subcommand, ValueEnum};
use spectra_core::rt::io::{AsyncBufReadExt, AsyncWriteExt, BufReader, NextLine};
use spectra_core::rt::net::UnixStream;
use spectra_core::rt::time::timeout;

mod apps;
mod brightness;
mod capture;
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

#[derive(Parser)]
#[command(name = "spectra", version)]
pub struct Args {
    #[command(subcommand)]
    cmd: Cmd,
}

#[derive(Subcommand)]
enum Cmd {
    /// Run the daemon.
    Daemon,
    /// Run the daemon and the Quickshell shell together (058).
    Shell {
        /// Detach (new session); output goes to $XDG_STATE_HOME/spectra/shell.log.
        #[arg(short = 'd', long)]
        detach: bool,
        /// The qs binary (default: SPECTRA_QS, else qs on PATH).
        #[arg(long)]
        qs: Option<PathBuf>,
        /// The shell directory (default: SPECTRA_SHELL_DIR, the package's, else ./shell).
        #[arg(long)]
        shell_dir: Option<PathBuf>,
    },
    /// Print the daemon's current state as JSON.
    Status,
    /// Set a mode: gaming, sharing or one of your `[modes.<name>]`.
    Mode {
        #[arg(value_parser = parse_mode)]
        mode: spectra_core::model::Mode,
        #[arg(value_enum)]
        setting: SettingArg,
    },
    /// List notification history, newest first.
    History,
    /// Clear popups and notification history.
    Clear,
    /// Do not disturb (061): no popups but critical ones. Without a
    /// setting: print on or off.
    Dnd {
        #[arg(value_enum)]
        set: Option<notifications::DndArg>,
    },
    /// Delete one notification history entry.
    Delete { id: u32 },
    /// Lock the screen.
    Lock {
        /// Wait for the daemon to start (up to 60 s) instead of failing.
        #[arg(long)]
        wait: bool,
    },
    /// Start or stop a screen recording (the focused monitor by default).
    Record {
        /// Pick a region instead of a monitor.
        #[arg(long, conflicts_with = "pause")]
        region: bool,
        /// Include desktop audio.
        #[arg(long, conflicts_with = "pause")]
        sound: bool,
        /// Copy the finished recording to the clipboard.
        #[arg(long, conflicts_with = "pause")]
        clipboard: bool,
        /// Pause or resume the running recording.
        #[arg(long)]
        pause: bool,
    },
    /// Show, set or randomize the wallpaper.
    ///
    /// To pick one by eye: the launcher's wallpaper mode (type ">wall " in
    /// the launcher, or bind the global spectra:wallpaper, which opens it).
    Wallpaper {
        #[command(subcommand)]
        cmd: Option<wallpaper::WallpaperCmd>,
    },
    /// Airplane mode: rfkill blocks (on) or unblocks (off) every radio.
    Airplane {
        #[arg(value_enum, default_value = "toggle")]
        state: radios::Switch,
    },
    /// Displays (182): list, try extend/mirror/only, keep or revert, the
    /// main monitor, saved layouts, export.
    Displays {
        #[command(subcommand)]
        cmd: Option<displays::DisplaysCmd>,
    },
    /// Monitors: the remembered dock layouts (`monitors layouts`).
    Monitors {
        #[command(subcommand)]
        cmd: monitors::MonitorsCmd,
    },
    /// Change monitor brightness (all controllable monitors unless --monitor).
    Brightness {
        #[command(subcommand)]
        cmd: brightness::BrightnessCmd,
    },
    /// Settings › Fingerprints (171, 178): without a subcommand it opens;
    /// enroll starts a finger's scan there; list prints the fingers.
    Fingerprint {
        #[command(subcommand)]
        cmd: Option<fingerprint::FingerprintCmd>,
    },
    /// Game detection (057). Without a subcommand: the interactive window list.
    Game {
        #[command(subcommand)]
        cmd: Option<game::GameCmd>,
    },
    /// The music app (083): runs `spectra-music` with these arguments
    /// (`spectra music --help`).
    Music {
        #[arg(trailing_var_arg = true, allow_hyphen_values = true)]
        args: Vec<String>,
    },
    /// The Home Assistant app (088): runs `spectra-home` with these
    /// arguments (`spectra home --help`).
    Home {
        #[arg(trailing_var_arg = true, allow_hyphen_values = true)]
        args: Vec<String>,
    },
    /// The calendar app (067, 090): runs `spectra-calendar` with these
    /// arguments (app, login, logout, list, sync, status, show, hide, quit;
    /// `spectra calendar --help`).
    Calendar {
        #[arg(trailing_var_arg = true, allow_hyphen_values = true)]
        args: Vec<String>,
    },
    /// The config files' schema (107).
    Config {
        #[command(subcommand)]
        cmd: config::ConfigCmd,
    },
    /// Modes and rules (127): list, check, explain.
    Rules {
        #[command(subcommand)]
        cmd: rules::RulesCmd,
    },
    /// Plugins (184): list them, or start one again.
    Plugin {
        #[command(subcommand)]
        cmd: plugins::PluginCmd,
    },
    /// Open the settings window (178), at a page if named.
    Settings {
        #[arg(value_parser = clap::builder::PossibleValuesParser::new(spectra_core::model::SETTINGS_PAGES))]
        page: Option<String>,
    },
    /// The welcome (173): without a subcommand, open it.
    Welcome {
        #[command(subcommand)]
        cmd: Option<welcome::WelcomeCmd>,
    },
    /// Run a command once `spectra-signed-in.target` is active (after the
    /// vault's first unlock or the welcome), e.g. an exec line in
    /// hyprland.lua: `spectra after-unlock -- signal-desktop`.
    AfterUnlock {
        #[arg(trailing_var_arg = true, allow_hyphen_values = true, required = true)]
        cmd: Vec<String>,
    },
    /// The router (196): nodes, contracts, providers and absent needs;
    /// `watch <contract>` follows one contract, `schema <contract>` prints its schema.
    Graph {
        #[command(subcommand)]
        cmd: Option<graph::GraphCmd>,
        #[arg(long)]
        json: bool,
    },
    /// What a screen share hides (130): without a subcommand, what is
    /// hidden now and why; show/hide/reset change it for this share only.
    Privacy {
        #[command(subcommand)]
        cmd: Option<privacy::PrivacyCmd>,
        #[arg(long)]
        json: bool,
    },
}

fn parse_mode(s: &str) -> Result<spectra_core::model::Mode, String> {
    spectra_core::model::Mode::parse(s)
}

#[derive(Clone, ValueEnum)]
enum SettingArg {
    On,
    Off,
    Auto,
}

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

pub(crate) type Lines = spectra_core::rt::io::Lines<BufReader<UnixStream>>;

/// Connects and checks the hello line.
pub(crate) async fn connect(path: &Path) -> anyhow::Result<(Lines, UnixStream)> {
    let stream = match UnixStream::connect(path).await {
        Ok(s) => s,
        Err(_) => anyhow::bail!("spectra daemon not running"),
    };
    let (r, w) = (stream.clone(), stream);
    let mut lines = BufReader::new(r).lines();
    let hello = lines
        .next_line()
        .await?
        .ok_or_else(|| anyhow::anyhow!("daemon closed connection"))?;
    let v: serde_json::Value = serde_json::from_str(&hello)?;
    let version = v["version"].as_u64().unwrap_or(0);
    if version != spectra_core::protocol::PROTOCOL_VERSION as u64 {
        anyhow::bail!(
            "protocol mismatch (daemon v{version}, cli v{})",
            spectra_core::protocol::PROTOCOL_VERSION
        );
    }
    Ok((lines, w))
}

pub(crate) async fn next_state(lines: &mut Lines) -> anyhow::Result<String> {
    while let Some(l) = lines.next_line().await? {
        if l.contains(r#""type":"state""#) {
            return Ok(l);
        }
    }
    anyhow::bail!("daemon closed connection")
}

/// Sends one fire-and-forget message after the initial state.
async fn send(path: &Path, msg: serde_json::Value) -> anyhow::Result<()> {
    let (mut lines, mut w) = connect(path).await?;
    next_state(&mut lines).await?;
    w.write_all(format!("{msg}\n").as_bytes()).await?;
    w.flush().await?;
    Ok(())
}

pub async fn status(path: &Path) -> anyhow::Result<()> {
    let (mut lines, _w) = connect(path).await?;
    println!("{}", next_state(&mut lines).await?);
    Ok(())
}

pub async fn mode(path: &Path, mode: &str, setting: &str) -> anyhow::Result<()> {
    let (mut lines, mut w) = connect(path).await?;
    // Consume the initial state so the next one reflects our request.
    next_state(&mut lines).await?;
    let msg = serde_json::json!({"type":"mode","mode":mode,"setting":setting});
    w.write_all(format!("{msg}\n").as_bytes()).await?;
    let _ = timeout(Duration::from_secs(1), next_state(&mut lines)).await;
    Ok(())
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
