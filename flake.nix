{
    description = "Spectra: context-aware desktop shell for Hyprland with swappable designs (Rust core + Quickshell QML)";

    inputs = {
        nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
        flake-parts = {
            url = "github:hercules-ci/flake-parts";
            inputs.nixpkgs-lib.follows = "nixpkgs";
        };
        import-tree.url = "github:vic/import-tree";
        # Dependencies build once per Cargo.lock; a Rust edit rebuilds only our crates.
        crane.url = "github:ipetkov/crane";
        git-hooks = {
            url = "github:cachix/git-hooks.nix";
            inputs = {
                flake-compat.follows = "";
                nixpkgs.follows = "nixpkgs";
            };
        };
        treefmt-nix = {
            url = "github:numtide/treefmt-nix";
            inputs.nixpkgs.follows = "nixpkgs";
        };
        # The other Spectra repos, at their tags (tools/workspace overrides them).
        # Unreleased (174), temporary: the kit branch `nextcloud` (the shared
        # accounts nextcloud-core needs) until it is tagged; then
        # git+https://github.com/spectra-org/kit?ref=refs/tags/<tag>, as in Cargo.toml.
        kit = {
            url = "git+file:///home/jesse/Projects/Private/spectra-org/kit?ref=nextcloud";
            inputs = {
                nixpkgs.follows = "nixpkgs";
                flake-parts.follows = "flake-parts";
                import-tree.follows = "import-tree";
                crane.follows = "crane";
                git-hooks.follows = "git-hooks";
                treefmt-nix.follows = "treefmt-nix";
            };
        };
        music = {
            url = "git+https://github.com/spectra-org/music?ref=refs/tags/v0.4.3";
            inputs = {
                nixpkgs.follows = "nixpkgs";
                flake-parts.follows = "flake-parts";
                import-tree.follows = "import-tree";
                crane.follows = "crane";
                git-hooks.follows = "git-hooks";
                treefmt-nix.follows = "treefmt-nix";
                kit.follows = "kit";
            };
        };
        calendar = {
            url = "git+https://github.com/spectra-org/calendar?ref=refs/tags/v0.4.1";
            inputs = {
                nixpkgs.follows = "nixpkgs";
                flake-parts.follows = "flake-parts";
                import-tree.follows = "import-tree";
                crane.follows = "crane";
                git-hooks.follows = "git-hooks";
                treefmt-nix.follows = "treefmt-nix";
                kit.follows = "kit";
            };
        };
        home = {
            url = "git+https://github.com/spectra-org/home?ref=refs/tags/v0.3.3";
            inputs = {
                nixpkgs.follows = "nixpkgs";
                flake-parts.follows = "flake-parts";
                import-tree.follows = "import-tree";
                crane.follows = "crane";
                git-hooks.follows = "git-hooks";
                treefmt-nix.follows = "treefmt-nix";
                kit.follows = "kit";
            };
        };
        vault = {
            url = "git+https://github.com/spectra-org/vault?ref=refs/tags/v0.4.5";
            inputs = {
                nixpkgs.follows = "nixpkgs";
                flake-parts.follows = "flake-parts";
                import-tree.follows = "import-tree";
                crane.follows = "crane";
                git-hooks.follows = "git-hooks";
                treefmt-nix.follows = "treefmt-nix";
                kit.follows = "kit";
            };
        };
        theming = {
            url = "git+https://github.com/spectra-org/theming?ref=refs/tags/v0.5.5";
            inputs = {
                nixpkgs.follows = "nixpkgs";
                flake-parts.follows = "flake-parts";
                import-tree.follows = "import-tree";
                crane.follows = "crane";
                git-hooks.follows = "git-hooks";
                treefmt-nix.follows = "treefmt-nix";
                kit.follows = "kit";
            };
        };
        files = {
            url = "git+https://github.com/spectra-org/files?ref=refs/tags/v0.2.0";
            inputs = {
                nixpkgs.follows = "nixpkgs";
                flake-parts.follows = "flake-parts";
                import-tree.follows = "import-tree";
                crane.follows = "crane";
                git-hooks.follows = "git-hooks";
                treefmt-nix.follows = "treefmt-nix";
                kit.follows = "kit";
            };
        };
        # Unreleased (174), temporary: the nextcloud repo's `sync` branch (local)
        # until nextcloud v0.1.0 is tagged; then
        # git+https://github.com/spectra-org/nextcloud?ref=refs/tags/v0.1.0
        nextcloud = {
            url = "git+file:///home/jesse/Projects/Private/spectra-org/nextcloud?ref=sync";
            inputs = {
                nixpkgs.follows = "nixpkgs";
                flake-parts.follows = "flake-parts";
                import-tree.follows = "import-tree";
                crane.follows = "crane";
                git-hooks.follows = "git-hooks";
                treefmt-nix.follows = "treefmt-nix";
                kit.follows = "kit";
            };
        };
    };

    # One flake-parts module per concern under nix/flake/.
    outputs = inputs: inputs.flake-parts.lib.mkFlake {inherit inputs;} (inputs.import-tree ./nix/flake);
}
