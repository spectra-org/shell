# Everything for home-manager: the shell and every app (homeManagerModules.default).
{
    imports = [
        ./shell
        ((import ../../sources.nix).music + "/nix/home")
        ((import ../../sources.nix).calendar + "/nix/home")
        ((import ../../sources.nix).home + "/nix/home")
        ((import ../../sources.nix).vault + "/nix/home")
        ((import ../../sources.nix).theming + "/nix/home")
        ((import ../../sources.nix).files + "/nix/home")
        ((import ../../sources.nix).vault + "/browser/nix/home")
    ];
}
