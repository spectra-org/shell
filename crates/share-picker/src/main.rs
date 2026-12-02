fn main() {
    std::process::exit(spectra_share_picker::main(
        std::env::args().skip(1).collect(),
    ));
}
