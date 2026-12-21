pkgs:
with pkgs; [
    socat
    libnotify
    dbus
    ddcutil
    brightnessctl
    pipewire # pw-dump: the screen-share portal's streams
    mpv-unwrapped # music player
    grim
    slurp
    swappy
    wl-clipboard
    gpu-screen-recorder
    xdg-utils
    coreutils
    watchexec # tools/dev --watch
    qt6.qtshadertools # qsb: tools/shaders/build.sh
    xvfb # the gallery renders on Mesa llvmpipe under Xvfb, so shaders show
    sway # tools/shell-load: a headless compositor with layer shell
    # tools/plugins-qml-test/pointer.py: a lasting virtual pointer for headless sway
    (python3.withPackages (ps: [ps.pywayland]))
    wlr-protocols
    wayland-scanner # its wayland.xml, for pointer.py
    mangohud # tools/mangohud/spectra-mangohud
    jq # tools/welcome-test: reads the state
]
