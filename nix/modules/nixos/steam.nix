# programs.spectra.steam: MangoHud in Steam's runtime, for the game overlay.
{
    config,
    lib,
    pkgs,
    ...
}: {
    options.programs.spectra.steam.mangohud.enable = lib.mkEnableOption ''
        MangoHud in Steam's runtime with Spectra's MangoHud.conf, for the game
        overlay's FPS in Proton and Vulkan games. Sets
        `programs.steam.package` with mkDefault: if you set it yourself, add
        `extraPkgs = p: [ p.mangohud ]` and the `extraProfile` line from 092
        there instead'';

    config = lib.mkIf config.programs.spectra.steam.mangohud.enable {
        programs.steam.package = lib.mkDefault (pkgs.steam.override {
            extraPkgs = p: [p.mangohud];
            extraProfile = ''export MANGOHUD=1 MANGOHUD_CONFIGFILE="$HOME/.config/spectra/MangoHud.conf"'';
        });
    };
}
