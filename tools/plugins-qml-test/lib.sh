# Shared by load.sh and popouts.sh (inside tools/sandbox): a headless sway
# and a fake Hyprland for `spectra shell`.

# A headless sway without Xwayland or input devices; sets $sock (its
# WAYLAND_DISPLAY) and $SWAYSOCK. $1: a scratch dir.
start_sway() {
    printf 'xwayland disable\noutput HEADLESS-1 resolution 1920x1080\n' >"$1/sway.conf"
    WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1 \
        sway -c "$1/sway.conf" >"$1/sway.log" 2>&1 &
    sock=
    for _ in $(seq 100); do
        sock=$(cd "$XDG_RUNTIME_DIR" && ls wayland-* 2>/dev/null | grep -v lock | head -1) || true
        [ -n "$sock" ] && break
        sleep 0.1
    done
    [ -n "$sock" ] || {
        echo "sway did not start:" >&2
        cat "$1/sway.log" >&2
        return 1
    }
    SWAYSOCK=$(ls "$XDG_RUNTIME_DIR"/sway-ipc.*.sock 2>/dev/null | head -1)
    export SWAYSOCK
}

# A fake Hyprland on socat (empty answers, a silent event socket): the
# daemon needs one. $1: a scratch dir, $2: its instance signature.
start_fake_hyprland() {
    local hypr=$XDG_RUNTIME_DIR/hypr/$2
    mkdir -p "$hypr"
    printf '#!/bin/sh\ndd bs=256 count=1 >/dev/null 2>&1\necho "[]"\n' >"$1/hypr.sh"
    chmod +x "$1/hypr.sh"
    socat UNIX-LISTEN:"$hypr/.socket.sock",fork EXEC:"$1/hypr.sh" 2>/dev/null &
    socat UNIX-LISTEN:"$hypr/.socket2.sock",fork SYSTEM:'sleep 600' 2>/dev/null &
}
