//! The checks step (CK1): read-only, what would silently break. Each row
//! says what was found and a line to copy that fixes it; nothing is run
//! or changed.

pub mod bus;
pub mod extra;
pub mod procs;

use std::sync::Arc;
use std::time::Duration;

use spectra_core::model::{CheckStatus, WelcomeCheck};

use crate::config::Extra;
use crate::units::Units;
use bus::{Keyring, SessionBus};
use procs::Procs;

/// The adapters the checks read through (fakes in tests).
#[derive(Clone)]
pub struct Deps {
    pub bus: Arc<dyn SessionBus>,
    pub units: Arc<dyn Units>,
    pub procs: Arc<dyn Procs>,
}

impl Deps {
    pub fn real() -> Self {
        Deps {
            bus: Arc::new(bus::ZbusSession),
            units: Arc::new(crate::units::Systemctl),
            procs: Arc::new(procs::ProcFs),
        }
    }
}

/// What the checks depend on in the config of other features.
#[derive(Clone, Debug, Default)]
pub struct Context {
    /// `[notifications] enable`: the daemon should own the name.
    pub notifications: bool,
    /// `[polkit] enable` as the state's `polkit` part says; `None`: no
    /// polkit feature in this build.
    pub polkit: Option<bool>,
}

fn row(id: &str, label: &str, status: CheckStatus, detail: impl Into<String>) -> WelcomeCheck {
    WelcomeCheck {
        id: id.into(),
        label: label.into(),
        status,
        detail: detail.into(),
        fix: None,
        help: None,
    }
}

fn fix(mut c: WelcomeCheck, line: &str) -> WelcomeCheck {
    if c.status != CheckStatus::Ok {
        c.fix = Some(line.into());
    }
    c
}

const NOTIFICATIONS: &str = "org.freedesktop.Notifications";
const PORTAL: &str = "org.freedesktop.portal.Desktop";
const PORTAL_HYPRLAND: &str = "org.freedesktop.impl.portal.desktop.hyprland";
const SESSION: &str = "graphical-session.target";

async fn notifications(d: &Deps) -> WelcomeCheck {
    let label = "Spectra shows the notifications";
    match d.bus.owner_pid(NOTIFICATIONS).await {
        Some(p) if p == d.procs.own_pid() => row("notifications", label, CheckStatus::Ok, ""),
        Some(p) => {
            let who = d.procs.name(p).unwrap_or_else(|| format!("pid {p}"));
            fix(
                row(
                    "notifications",
                    label,
                    CheckStatus::Fail,
                    format!("{who} owns the notification name"),
                ),
                "Stop the other notification daemon (mako, dunst, swaync, another shell); only one can own it",
            )
        }
        // No other daemon to stop: no line.
        None => row(
            "notifications",
            label,
            CheckStatus::Fail,
            "nobody owns the notification name",
        ),
    }
}

fn polkit(d: &Deps) -> WelcomeCheck {
    let others = procs::polkit_agents(&d.procs.names());
    let label = "No other polkit agent";
    let c = if others.is_empty() {
        row("polkit", label, CheckStatus::Ok, "")
    } else {
        row(
            "polkit",
            label,
            CheckStatus::Fail,
            format!("{} runs too: one agent per session", others.join(", ")),
        )
    };
    fix(
        c,
        "Remove the other agent from your autostart (e.g. services.hyprpolkitagent.enable = false)",
    )
}

/// The Secret Service row, and the default collection's row when its
/// owner answered. Each says only what was read: the provider by its
/// owner's process, a fix line only where it is that provider's own.
async fn secrets(d: &Deps) -> Vec<WelcomeCheck> {
    let label = "A Secret Service keeps the sign-ins";
    let Some(pid) = d.bus.owner_pid(bus::SECRETS).await else {
        let c = if d.bus.activatable(bus::SECRETS).await {
            row("secrets", label, CheckStatus::Ok, "starts on demand")
        } else {
            fix(
                row(
                    "secrets",
                    label,
                    CheckStatus::Fail,
                    "nothing provides org.freedesktop.secrets",
                ),
                "Run one Secret Service, e.g. services.gnome-keyring.enable = true (home-manager) or KeePassXC with its Secret Service integration",
            )
        };
        return vec![c];
    };
    let who = d.procs.name(pid).map(|n| bus::provider(&n));
    let s = row(
        "secrets",
        label,
        CheckStatus::Ok,
        who.clone().unwrap_or_default(),
    );
    let gnome = who.as_deref() == Some(bus::GNOME_KEYRING);
    let klabel = "The default keyring is unlocked";
    let k = match d.bus.keyring().await {
        Keyring::Unlocked => row("keyring", klabel, CheckStatus::Ok, ""),
        Keyring::Locked => {
            let c = row("keyring", klabel, CheckStatus::Warn, "locked");
            if gnome {
                fix(
                    c,
                    "Unlock it at login: security.pam.services.<your greeter>.enableGnomeKeyring = true",
                )
            } else {
                c
            }
        }
        Keyring::NoDefault => row(
            "keyring",
            klabel,
            CheckStatus::Warn,
            "no default collection",
        ),
        Keyring::Unknown => return vec![s],
    };
    vec![s, k]
}

async fn service(d: &Deps, id: &str, name: &str, label: &str, line: &str) -> WelcomeCheck {
    let c = if d.bus.owner_pid(name).await.is_some() {
        row(id, label, CheckStatus::Ok, "")
    } else if d.bus.activatable(name).await {
        row(id, label, CheckStatus::Ok, "starts on demand")
    } else {
        row(id, label, CheckStatus::Fail, format!("{name} is missing"))
    };
    fix(c, line)
}

async fn session(d: &Deps) -> WelcomeCheck {
    let label = "Spectra runs under graphical-session.target";
    let c = match d.procs.own_unit() {
        Some(u) if u.ends_with(".service") => {
            let mut deps = String::new();
            for p in ["PartOf", "BindsTo", "WantedBy"] {
                deps += &d.units.property(&u, p).await.unwrap_or_default();
                deps += " ";
            }
            if deps.split_whitespace().any(|t| t == SESSION) {
                row("session", label, CheckStatus::Ok, u)
            } else {
                row(
                    "session",
                    label,
                    CheckStatus::Warn,
                    format!("{u} is not tied to {SESSION}"),
                )
            }
        }
        Some(u) => row(
            "session",
            label,
            CheckStatus::Warn,
            format!("started outside a service ({u})"),
        ),
        None => row("session", label, CheckStatus::Warn, "no systemd unit found"),
    };
    fix(
        c,
        "programs.spectra.shell.enable = true (home-manager): spectra.service, part of graphical-session.target",
    )
}

/// Every check, in the step's order; the extras last.
pub async fn run(d: &Deps, cx: &Context, extras: &[Extra], limit: Duration) -> Vec<WelcomeCheck> {
    let mut out = Vec::new();
    if cx.notifications {
        out.push(notifications(d).await);
    }
    if cx.polkit == Some(true) {
        out.push(polkit(d));
    }
    out.extend(secrets(d).await);
    out.push(
        service(
            d,
            "portal",
            PORTAL,
            "xdg-desktop-portal",
            "xdg.portal.enable = true",
        )
        .await,
    );
    out.push(
        service(
            d,
            "portal-hyprland",
            PORTAL_HYPRLAND,
            "The portal's Hyprland backend (screen sharing)",
            "xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-hyprland ]",
        )
        .await,
    );
    out.push(session(d).await);
    for (i, e) in extras.iter().enumerate() {
        out.push(extra::run(i, e, limit).await);
    }
    out
}

/// The checks before they ran (the step shows them as pending).
pub fn pending(cx: &Context, extras: &[Extra]) -> Vec<WelcomeCheck> {
    let mut ids: Vec<(String, String)> = Vec::new();
    if cx.notifications {
        ids.push((
            "notifications".into(),
            "Spectra shows the notifications".into(),
        ));
    }
    if cx.polkit == Some(true) {
        ids.push(("polkit".into(), "No other polkit agent".into()));
    }
    ids.push((
        "secrets".into(),
        "A Secret Service keeps the sign-ins".into(),
    ));
    ids.push(("portal".into(), "xdg-desktop-portal".into()));
    ids.push((
        "portal-hyprland".into(),
        "The portal's Hyprland backend (screen sharing)".into(),
    ));
    ids.push((
        "session".into(),
        "Spectra runs under graphical-session.target".into(),
    ));
    for (i, e) in extras.iter().enumerate() {
        ids.push((format!("extra:{i}"), e.name.clone()));
    }
    ids.into_iter()
        .map(|(id, label)| WelcomeCheck {
            id,
            label,
            status: CheckStatus::Pending,
            detail: String::new(),
            fix: None,
            help: None,
        })
        .collect()
}
