# The modules build from the trees they are given (160): the flake passes its
# inputs, so an --override-input reaches homeManagerModules.default and
# nixosModules.default (the shell's packages too, through spectraSources).
t: let
    inherit (t) lib nc;
    s = import ../../sources.nix;
    # The kit and files under other store paths, as an override gives them.
    moved = name:
        builtins.path {
            path = s.${name};
            name = "${name}-override";
        };
    given =
        s
        // {
            kit = moved "kit";
            files = moved "files";
        };
    hm = lib.evalModules {
        modules = [t.stubs.hm (import ../../modules/home/all.nix given) {_module.args.pkgs = t.consumerPkgs;}];
    };
    nixos = lib.evalModules {
        modules = [t.stubs.nixos (import ../../modules/nixos/all.nix given) {_module.args.pkgs = t.pkgs;}];
    };
    # The option is declared in a file of `tree`.
    from = tree: opt: lib.any (d: lib.hasPrefix (nc "${tree}/") (nc (toString d))) opt.declarations;
in
    assert lib.assertMsg (from given.files hm.options.programs.spectra.files.enable) "home: files' module not from the given tree";
    assert lib.assertMsg (from given.kit hm.options.programs.spectra.advanced.quickshell) "home: the kit's common module not from the given tree";
    assert lib.assertMsg (nc hm._module.args.spectraSources.kit == nc given.kit) "home: the shell's packages don't get the given trees";
    assert lib.assertMsg (from given.files nixos.options.programs.spectra.files.portal.enable) "nixos: files' module not from the given tree";
    assert lib.assertMsg (from given.kit nixos.options.programs.spectra.users) "nixos: the kit's common module not from the given tree"; ''
        echo "sources: the modules build from the trees they are given"
    ''
