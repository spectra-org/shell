# programs.spectra.steam: MangoHud in Steam's runtime, for the game overlay.
{
    config,
    lib,
    pkgs,
    ...
}: {
    options.programs.spectra.steam.mangohud.enable = lib.mkEnableOption ''
        MangoHud in Steam's runtime, so the game overlay shows the frame rate
        of Steam games (Proton and native Vulkan). MangoHud draws nothing:
        Spectra's MangoHud.conf only logs, and the overlay reads the log. Sets
        `programs.steam.package` with mkDefault; if you set it yourself, add
        `extraPkgs = p: [ p.mangohud ]` and
        `extraProfile = "export MANGOHUD=1 MANGOHUD_CONFIGFILE=$HOME/.config/spectra/MangoHud.conf"`
        to yours'';

    config = lib.mkIf config.programs.spectra.steam.mangohud.enable {
        programs.steam.package = lib.mkDefault (pkgs.steam.override {
            extraPkgs = p: [p.mangohud];
            extraProfile = ''export MANGOHUD=1 MANGOHUD_CONFIGFILE="$HOME/.config/spectra/MangoHud.conf"'';
        });
    };
}
