//! The commands and their flags, as clap parses them; `run` dispatches them.

use std::path::PathBuf;

use clap::{Parser, Subcommand, ValueEnum};

use super::{
    brightness, config, displays, fingerprint, game, graph, monitors, notifications, plugins,
    privacy, radios, rules, wallpaper, welcome,
};

#[derive(Parser)]
#[command(name = "spectra", version)]
pub struct Args {
    #[command(subcommand)]
    pub(super) cmd: Cmd,
}

#[derive(Subcommand)]
pub(super) enum Cmd {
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
pub(super) enum SettingArg {
    On,
    Off,
    Auto,
}
