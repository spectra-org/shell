# shellcheck shell=bash
# The session of a live test: the nested Hyprland (tools/demo/stage.sh keeps
# its safety rules), `spectra shell` on it, the virtual pointer and keyboard.

# The lines given are added to hyprland.lua.
live_hypr() {
    host_up "$rt" "$render_node"
    cat >"$rt/hyprland.lua" <<'LUA'
hl.monitor({ output = "WAYLAND-1", mode = "1920x1080", position = "0x0", scale = "1" })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0 },
    animations = { enabled = false },
    cursor = { no_hardware_cursors = 1 },
})
hl.layer_rule({ match = { namespace = "spectra-bar-popout" }, no_anim = true })
LUA
    printf '%s\n' "$@" >>"$rt/hyprland.lua"
    hypr_up "$rt" "$hypr" "$rt/hyprland.lua"
    export WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG
}
# hyprctl on the nested Hyprland, never the session's.
hc() { hyprctl -i "$HYPR_SIG" "$@"; }

# The bar's entries (a TOML list's inside), and no welcome window.
live_bar() { printf '\n[bar]\nentries = [%s]\n\n[welcome]\nenable = false\n' "$1" >>"$SPECTRA_CONFIG"; }

# Starts the shell and waits for its bar, then LIVE_SETTLE (3) seconds.
#   live_shell [more node dirs, colon-separated]
live_shell() {
    local _
    QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_NODES=$repo/nodes${1:+:$1} \
        "$bin" shell --shell-dir "$shell_dir" >"$rt/shell.log" 2>&1 &
    for _ in $(seq 150); do
        layer_up spectra-bar 2>/dev/null && break
        sleep 0.2
    done
    sleep "${LIVE_SETTLE:-3}"
}

live_pointer() {
    . "$repo/tools/demo/pointer.sh"
    pointer_up "$rt"
}

# A keyboard on the seat for the whole run (it only waits): without one
# Hyprland sends no keyboard enter, and a short wtype's first keys are lost.
live_keyboard() {
    wtype -s 3600000 -k Shift_L >/dev/null 2>&1 &
    sleep 0.5
}

# For scenarios whose coordinates assume the bar on the left edge.
live_bar_on_left() {
    local at
    at=$(hc layers -j | jq -r '.[].levels[][] | select(.namespace == "spectra-bar") | "\(.x),\(.y)"')
    [ "$at" = 0,0 ] || {
        echo "$LIVE_NAME: the bar is at $at, not on the left edge" >&2
        exit 1
    }
}
