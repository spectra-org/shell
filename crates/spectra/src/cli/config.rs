//! `spectra config …` (107): the schema, the Nix options, a file check. Needs
//! no socket: it runs at build time, without XDG_RUNTIME_DIR.

use std::path::PathBuf;

use clap::Subcommand;

use crate::schema::{self, File};

#[derive(Subcommand)]
pub enum ConfigCmd {
    /// Print a config file's JSON Schema (for editors, e.g. taplo).
    Schema {
        #[arg(value_enum, default_value = "spectra")]
        file: File,
    },
    /// Print a config file's typed home-manager options (nix/options/generated).
    Nix {
        #[arg(value_enum, default_value = "spectra")]
        file: File,
    },
    /// Load and validate a config file as the daemon or the app would.
    Check {
        path: PathBuf,
        /// Which file it is (music, calendar, home: the apps' own files).
        #[arg(long, value_enum, default_value = "spectra")]
        file: File,
    },
}

pub fn run(cmd: ConfigCmd) -> anyhow::Result<()> {
    match cmd {
        ConfigCmd::Schema { file } => {
            let mut s = schema::json(file);
            if file == File::Spectra {
                let fs = crate::features::list(Default::default())?;
                schema::kinds::extend(&mut s, &crate::features::registry(&fs));
            }
            println!("{}", serde_json::to_string_pretty(&s)?);
        }
        ConfigCmd::Nix { file } => print!("{}", schema::nix::render(file)),
        ConfigCmd::Check { path, file } => {
            for w in schema::check(file, &path)? {
                eprintln!("spectra: config warning: {w}");
            }
            println!("{}: ok", path.display());
        }
    }
    Ok(())
}
