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
        # Between releases: their master branches, as in Cargo.toml.
        kit = {
            url = "git+https://github.com/spectra-org/kit?ref=master";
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
            url = "git+https://github.com/spectra-org/music?ref=master";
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
            url = "git+https://github.com/spectra-org/calendar?ref=master";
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
            url = "git+https://github.com/spectra-org/home?ref=master";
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
            url = "git+https://github.com/spectra-org/vault?ref=master";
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
            url = "git+https://github.com/spectra-org/theming?ref=master";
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
            url = "git+https://github.com/spectra-org/files?ref=master";
            inputs = {
                nixpkgs.follows = "nixpkgs";
                flake-parts.follows = "flake-parts";
                import-tree.follows = "import-tree";
                crane.follows = "crane";
                git-hooks.follows = "git-hooks";
                treefmt-nix.follows = "treefmt-nix";
                kit.follows = "kit";
                nextcloud.follows = "nextcloud";
                connect.follows = "connect";
            };
        };
        connect = {
            url = "git+https://github.com/spectra-org/connect?ref=master";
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
        nextcloud = {
            url = "git+https://github.com/spectra-org/nextcloud?ref=master";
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
