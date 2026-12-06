# The modules build from the trees they are given (160): the flake passes its
# inputs, so an --override-input reaches homeManagerModules.default and
# nixosModules.default (the shell's packages too, through spectraSources).
# The kit and files are given as stand-in trees from this repo (./moved: the
# real module plus a marker option), not as store copies made during eval,
# which `nix flake check --no-build` cannot add to the store.
t: let
    inherit (t) lib nc;
    s = import ../../sources.nix;
    given =
        s
        // {
            kit = ./moved/kit;
            files = ./moved/files;
        };
    hm = lib.evalModules {
        modules = [t.stubs.hm (import ../../modules/home/all.nix given) {_module.args.pkgs = t.consumerPkgs;}];
    };
    nixos = lib.evalModules {
        modules = [t.stubs.nixos (import ../../modules/nixos/all.nix given) {_module.args.pkgs = t.pkgs;}];
    };
    marked = opts: name: opts ? spectraTest.${name};
in
    assert lib.assertMsg (marked hm.options "filesHome") "home: files' module not from the given tree";
    assert lib.assertMsg (marked hm.options "kitHome") "home: the kit's common module not from the given tree";
    assert lib.assertMsg (nc hm._module.args.spectraSources.kit == nc given.kit) "home: the shell's packages don't get the given trees";
    assert lib.assertMsg (marked nixos.options "filesNixos") "nixos: files' module not from the given tree";
    assert lib.assertMsg (marked nixos.options "kitNixos") "nixos: the kit's common module not from the given tree";
    assert lib.assertMsg (hm.options.programs.spectra.files.enable.declarations != []) "home: files' real options are gone"; ''
        echo "sources: the modules build from the trees they are given"
    ''
