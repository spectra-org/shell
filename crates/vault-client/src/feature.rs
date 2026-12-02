//! The vault's client as a daemon feature: wanted when the vault is on
//! (installed unless vault.toml says otherwise) and `SPECTRA_VAULT_AUTOSTART`
//! is not `0`; starts `spectra-vault serve`.

use spectra_core::feature::{Ctx, Dirs, Feature, Task};
use spectra_servicekit::installed;
use spectra_vault_core::{config, launch, paths};

use crate::{Opts, run};

pub struct VaultFeature;

impl Feature for VaultFeature {
    fn name(&self) -> &'static str {
        "vault"
    }

    /// Read by the shell (VaultHost), which tells the vault service.
    fn reactions(&self) -> spectra_core::reactions::Registry {
        spectra_core::reactions::Registry::new().setting(
            "privacy.vault",
            "The Passwords rows hide names and sites ([vault.modes] sharing says how)",
            false,
        )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(ctx.bus.clone(), opts(&ctx.dirs)?))])
    }
}

fn opts(dirs: &Dirs) -> anyhow::Result<Opts> {
    let cfg = config::load(&config::source(&paths::env)).unwrap_or_else(|e| {
        eprintln!("vault: config: {e:#}");
        Default::default()
    });
    let bin = launch::service_binary(&paths::env, launch::own_dir().as_deref());
    let socket = match paths::socket(&paths::env) {
        Some(s) => s,
        None => dirs.state("vault/service.sock")?,
    };
    let log = dirs.state("vault/service.log")?;
    let autostart = std::env::var_os("SPECTRA_VAULT_AUTOSTART").is_none_or(|v| v != "0");
    Ok(Opts {
        socket,
        wanted: autostart && installed::on(cfg.enable, cfg.enable_set, &bin),
        spawn: Box::new(move || launch::start_service(&paths::env, &bin, &["serve"], &log)),
    })
}
