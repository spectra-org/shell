{
    lib,
    stdenvNoCC,
    makeWrapper,
    quickshell,
    ddcutil,
    brightnessctl,
    callPackage,
    mpv-unwrapped,
    # pw-dump: whether the screen-share portal still streams.
    pipewire,
    # dbus-send: the media clock re-reads browser players' position and length.
    dbus,
    grim,
    slurp,
    swappy,
    wl-clipboard,
    libnotify,
    gpu-screen-recorder,
    xdg-utils,
    coreutils,
    # systemd-run: apps start in their own scope under app.slice; after the
    # system's on PATH, so the one matching the running manager wins.
    systemd,
    # FPS for the game overlay: spectra-mangohud runs a game with it.
    mangohud,
    # hyprland-share-picker: the share picker's fallback.
    xdg-desktop-portal-hyprland,
    # The standalone package bundles music; the home-manager module only when
    # programs.spectra.music.enable (like the others).
    spectra-music ? callPackage ((import ./sources.nix).music + "/nix/package.nix") {},
    # Optional: null leaves the app out.
    spectra-calendar ? null,
    spectra-home ? null,
    spectra-vault ? null,
    spectra-workspace ? callPackage ./workspace.nix {},
    spectra-qml-kit ? callPackage ((import ./sources.nix).kit + "/qml/nix/package.nix") {},
    spectra-shell-files ? callPackage ./shell-files.nix {inherit spectra-qml-kit;},
}:
stdenvNoCC.mkDerivation {
    pname = "spectra";
    version = (lib.importTOML ../crates/spectra/Cargo.toml).package.version;

    src = lib.fileset.toSource {
        root = ../.;
        fileset = lib.fileset.unions [../tools/mangohud ../nodes];
    };

    nativeBuildInputs = [makeWrapper];

    dontConfigure = true;
    dontBuild = true;
    installPhase = ''
        runHook preInstall
        install -Dm755 ${spectra-workspace}/bin/spectra $out/bin/spectra
        # xdph's custom_picker_binary: finds the shell beside it.
        install -Dm755 ${spectra-workspace}/bin/spectra-share-picker $out/bin/spectra-share-picker
        wrapProgram $out/bin/spectra-share-picker --set-default SPECTRA_QS ${quickshell}/bin/qs \
          --set-default SPECTRA_SHARE_PICKER_FALLBACK ${xdg-desktop-portal-hyprland}/bin/hyprland-share-picker
        mkdir -p $out/share/spectra
        cp -r ${spectra-shell-files} $out/share/spectra/shell
        chmod -R u+w $out/share/spectra/shell
        # The router's nodes (196): their node.toml and QML.
        cp -r nodes $out/share/spectra/nodes
        # FPS: Spectra's MangoHud settings and the launch-option wrapper.
        install -Dm644 tools/mangohud/MangoHud.conf $out/share/spectra/MangoHud.conf
        install -Dm755 tools/mangohud/spectra-mangohud $out/bin/spectra-mangohud
        substituteInPlace $out/bin/spectra-mangohud \
          --replace-fail '@conf@' "$out/share/spectra/MangoHud.conf" \
          --replace-fail '@mangohud@' "${mangohud}/bin/mangohud"
        # The apps it bundles; one left out (null) is off unless found on PATH.
        wrapProgram $out/bin/spectra --set-default SPECTRA_QS ${quickshell}/bin/qs \
          ${lib.optionalString (spectra-music != null) "--set-default SPECTRA_MUSIC ${spectra-music}/bin/spectra-music --set-default SPECTRA_MUSIC_SHELL_DIR ${spectra-music}/share/spectra-music/shell"} \
          ${lib.optionalString (spectra-calendar != null) "--set-default SPECTRA_CALENDAR ${spectra-calendar}/bin/spectra-calendar --set-default SPECTRA_CALENDAR_SHELL_DIR ${spectra-calendar}/share/spectra-calendar/shell"} \
          ${lib.optionalString (spectra-home != null) "--set-default SPECTRA_HOME ${spectra-home}/bin/spectra-home"} \
          ${lib.optionalString (spectra-vault != null) "--set-default SPECTRA_VAULT ${spectra-vault}/bin/spectra-vault"} \
          --prefix PATH : ${lib.makeBinPath [
            ddcutil
            brightnessctl
            mpv-unwrapped
            pipewire
            dbus
            grim
            slurp
            swappy
            wl-clipboard
            libnotify
            gpu-screen-recorder
            xdg-utils
            coreutils
        ]} \
          --suffix PATH : ${lib.makeBinPath [systemd]}
        runHook postInstall
    '';

    passthru = {inherit spectra-shell-files spectra-music spectra-calendar spectra-home spectra-vault spectra-workspace;};

    meta = {
        description = "Spectra: context-aware desktop shell for Hyprland (daemon, CLI and shell files)";
        license = lib.licenses.gpl3Only;
        mainProgram = "spectra";
    };
}
