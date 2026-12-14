{inputs, ...}: {
    # The shell (daemon, CLI, shell files, share picker), the options reference,
    # and the apps' packages under the names the monorepo had.
    perSystem = {
        config,
        inputs',
        pkgs,
        ...
    }: let
        kit = inputs'.kit.packages.spectra-qml-kit;
    in {
        packages = {
            default = pkgs.callPackage ../package.nix {
                inherit (inputs'.music.packages) spectra-music;
                inherit (inputs'.calendar.packages) spectra-calendar;
                inherit (config.packages) spectra-workspace spectra-shell-files;
                spectra-qml-kit = kit;
            };
            spectra-shell-files = pkgs.callPackage ../shell-files.nix {
                spectra-qml-kit = kit;
                sources = inputs.nixpkgs.lib.genAttrs (import ../qml-apps.nix) (n: inputs.${n});
            };
            # The options reference: options.md, options.html, options.json.
            docs = import ../docs.nix {inherit pkgs;};
            spectra-qml-kit = kit;
            inherit (inputs'.kit.packages) fonts;
            inherit (inputs'.music.packages) spectra-music;
            inherit (inputs'.calendar.packages) spectra-calendar;
            inherit (inputs'.home.packages) spectra-home;
            inherit (inputs'.theming.packages) spectra-theming;
            inherit (inputs'.files.packages) spectra-files;
            inherit (inputs'.connect.packages) spectra-connect;
            inherit (inputs'.nextcloud.packages) spectra-nextcloud;
            inherit (inputs'.vault.packages) spectra-vault spectra-fido-helper spectra-browser spectra-browser-xpi;
        };
    };
}
