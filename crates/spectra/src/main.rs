use clap::Parser;
use spectra::cli;

fn main() -> std::process::ExitCode {
    spectra::startup::begin();
    let args = cli::Args::parse();
    match spectra_core::rt::block_on(cli::run(args)) {
        Ok(()) => std::process::ExitCode::SUCCESS,
        Err(e) => {
            eprintln!("{}", cli::format_error(&e));
            std::process::ExitCode::FAILURE
        }
    }
}
