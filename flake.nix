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
        # Unreleased, temporary (the try integration): kit, music, calendar, home,
        # vault, files, nextcloud and connect are their local checkouts' branches
        # `try` (connect: `window`) until they are tagged; then their tags, as in
        # Cargo.toml.
        kit = {
            url = "git+file:///home/jesse/Projects/Private/spectra-org/kit?ref=try";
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
            url = "git+file:///home/jesse/Projects/Private/spectra-org/music?ref=try";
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
            url = "git+file:///home/jesse/Projects/Private/spectra-org/calendar?ref=try";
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
            url = "git+file:///home/jesse/Projects/Private/spectra-org/home?ref=try";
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
            url = "git+file:///home/jesse/Projects/Private/spectra-org/vault?ref=try";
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
            url = "git+file:///home/jesse/Projects/Private/spectra-org/files?ref=try";
            inputs = {
                nixpkgs.follows = "nixpkgs";
                flake-parts.follows = "flake-parts";
                import-tree.follows = "import-tree";
                crane.follows = "crane";
                git-hooks.follows = "git-hooks";
                treefmt-nix.follows = "treefmt-nix";
                kit.follows = "kit";
                nextcloud.follows = "nextcloud";
            };
        };
        # Unreleased (170): the connect repo's `window` branch (local) until connect
        # v0.1.0 is tagged; then git+https://github.com/spectra-org/connect?ref=refs/tags/v0.1.0
        connect = {
            url = "git+file:///home/jesse/Projects/Private/spectra-org/connect?ref=window";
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
        # Unreleased (174), temporary: the nextcloud repo's `try` branch (local)
        # until nextcloud is tagged; then its tag on GitHub, as in Cargo.toml.
        nextcloud = {
            url = "git+file:///home/jesse/Projects/Private/spectra-org/nextcloud?ref=try";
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
