# shellcheck shell=bash
# The demo's stage, sourced by tools/demo/record: a real Hyprland nested in a
# headless labwc, inside tools/sandbox and a device jail. Never a Hyprland
# without a compositor to nest in (it would pick DRM and ask logind for the
# seat); and it runs only with the nested-Hyprland rules of AGENTS.md.

# Re-runs the script in a mount namespace (inside the sandbox's) where the
# Hyprland that falls back to its DRM backend finds nothing (no input devices,
# no DRM card nodes, only one render node, no sound devices). The private
# /tmp comes from tools/sandbox (labwc's XWayland picks a display number by
# the lock files in /tmp, and from inside the PID namespace every lock of the
# session looks stale to it); a second bind of /tmp here fails in the nested
# user namespace.
#   jail_reexec <render node or ""> <script> <args...>
jail_reexec() {
    private_tmp_or_die
    [ "${DEMO_JAILED:-}" = 1 ] && return 0
    local node=$1 self=$2
    shift 2
    local stage
    stage=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/stage.sh
    exec unshare --user --map-root-user --mount -- \
        env DEMO_NODE="$node" DEMO_UID="$(id -u)" DEMO_GID="$(id -g)" \
        bash "$stage" "$self" "$@"
}

# Refuses to go on unless /tmp is tools/sandbox's own tmpfs ("sandbox-tmp"):
# outside it, or under a sandbox without the private /tmp, labwc's XWayland
# would rewrite the session's /tmp/.X*-lock files. The last /tmp entry of the
# mount table is the one in effect.
#   private_tmp_or_die [mountinfo file, default /proc/self/mountinfo]
private_tmp_or_die() {
    local info=${1:-/proc/self/mountinfo} fs
    fs=$(awk '$5 == "/tmp" { for (i = 7; i <= NF; i++) if ($i == "-") { f = $(i + 1) " " $(i + 2) } } END { print f }' "$info")
    [ "$fs" = "tmpfs sandbox-tmp" ] && return 0
    [ -n "$fs" ] || fs="no mount of its own"
    echo "record: /tmp is not the private tmpfs of tools/sandbox (found: $fs); refusing to start a compositor that could touch the session's /tmp/.X*-lock" >&2
    exit 1
}

# What the jail shows at the render node's path: the node itself, or with
# DEMO_VGEM=1 vgem's card node (llvmpipe's buffers are dumb buffers, which a
# render node refuses), so labwc, Hyprland and the apps all open that one.
#   _jail_node_source /dev/dri/renderD<n>
_jail_node_source() {
    local c
    if [ "${DEMO_VGEM:-}" = 1 ]; then
        sandbox_is_vgem "$1" || {
            echo "record: DEMO_VGEM=1 but $1 is not vgem's" >&2
            return 1
        }
        for c in /sys/class/drm/"${1##*/}"/device/drm/card*; do
            [ -e "/dev/dri/${c##*/}" ] && echo "/dev/dri/${c##*/}" && return 0
        done
        echo "record: no card node of vgem (tools/sandbox --vgem)" >&2
        return 1
    fi
    echo "$1"
}

# Root in the jail's namespace: the mounts, then the script as the user.
_jail_root() {
    set -e
    local self=$1 rt=$XDG_RUNTIME_DIR
    shift
    mount -t tmpfs -o size=1m demo-input /dev/input
    # No sound device either: the demo's PipeWire has null nodes only.
    [ ! -d /dev/snd ] || mount -t tmpfs -o size=1m demo-snd /dev/snd
    if [ -n "$DEMO_NODE" ]; then
        touch "$rt/.render-node"
        mount --bind "$(_jail_node_source "$DEMO_NODE")" "$rt/.render-node"
    fi
    mount -t tmpfs -o size=1m demo-dri /dev/dri
    if [ -n "$DEMO_NODE" ]; then
        touch "$DEMO_NODE"
        mount --bind "$rt/.render-node" "$DEMO_NODE"
    fi
    exec unshare --user --map-user="$DEMO_UID" --map-group="$DEMO_GID" -- \
        env -u DEMO_NODE -u DEMO_UID -u DEMO_GID DEMO_JAILED=1 "$self" "$@"
}

# The headless host compositor (labwc: it offers the xdg_wm_base 6 and
# wl_compositor 6 Hyprland's Wayland backend needs; sway and cage stop at 5).
#   host_up <runtime dir> <render node or "">
host_up() {
    local rt=$1 node=$2 renderer=(WLR_RENDERER=pixman)
    [ -n "$node" ] && renderer=(WLR_RENDERER=gles2 WLR_RENDER_DRM_DEVICE="$node")
    # vgem (DEMO_VGEM): its card node sits at the render node's path, which
    # wlroots refuses by name; it finds the device itself. llvmpipe is allowed.
    [ "${DEMO_VGEM:-}" != 1 ] || renderer=(WLR_RENDERER=gles2 WLR_RENDERER_ALLOW_SOFTWARE=1)
    mkdir -p "$rt/labwc"
    # Hyprland's window fills the output: its output takes the window's size.
    printf '%s\n' '<?xml version="1.0"?>' '<labwc_config><core><decoration>client</decoration><gap>0</gap></core>' \
        '<windowRules><windowRule identifier="*" serverDecoration="no"><action name="ToggleFullscreen"/></windowRule></windowRules>' \
        '</labwc_config>' \
        >"$rt/labwc/rc.xml"
    : >"$rt/labwc/autostart"
    env "${renderer[@]}" WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 LABWC_FALLBACK_OUTPUT=HEADLESS-1 \
        WAYLAND_DISPLAY= labwc ${DEMO_LABWC_DEBUG:+-d} -C "$rt/labwc" >"$rt/labwc.log" 2>&1 &
    HOST_PID=$!
    local _
    for _ in $(seq 100); do
        # A headless output starts at 1280x720.
        [ -S "$rt/wayland-0" ] && WAYLAND_DISPLAY=wayland-0 wlr-randr --output HEADLESS-1 \
            --custom-mode 1920x1080@60Hz && return 0
        sleep 0.1
    done
    echo "record: labwc did not start" >&2
    tail -20 "$rt/labwc.log" >&2
    return 1
}

# Nested Hyprland on the host's wayland-0, its Lua config from hypr_config.
# HYPRLAND_NO_SD_* and the no-op systemctl / dbus-update-activation-environment
# first in its PATH: it imports its environment into systemd and D-Bus at start
# regardless of the flags (0.57.1).
# Sets HYPR_SIG and HYPR_WL.
#   hypr_up <runtime dir> <Hyprland binary> <config>
hypr_up() {
    local rt=$1 bin=$2 conf=$3 c _ d
    mkdir -p "$rt/noop"
    # The cursor theme (Hyprland's and the apps'), from the icon themes on
    # XDG_DATA_DIRS.
    XCURSOR_PATH=
    local IFS=:
    for d in ${XDG_DATA_DIRS:-}; do
        [ -d "$d/icons" ] && XCURSOR_PATH=${XCURSOR_PATH:+$XCURSOR_PATH:}$d/icons
    done
    unset IFS
    export XCURSOR_PATH XCURSOR_THEME=${DEMO_CURSOR_THEME:-Adwaita} XCURSOR_SIZE=32
    export HYPRCURSOR_THEME=$XCURSOR_THEME HYPRCURSOR_SIZE=$XCURSOR_SIZE
    for c in systemctl dbus-update-activation-environment; do
        printf '#!/bin/sh\nexit 0\n' >"$rt/noop/$c"
        chmod +x "$rt/noop/$c"
    done
    env -u AQ_DRM_DEVICES -u HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY=wayland-0 \
        HYPRLAND_NO_SD_VARS=1 HYPRLAND_NO_SD_TARGET=1 PATH="$rt/noop:$PATH" \
        "$bin" -c "$conf" >"$rt/hyprland-start.log" 2>&1 &

    for _ in $(seq 150); do
        HYPR_SIG=$(ls "$rt/hypr" 2>/dev/null | head -1 || true)
        [ -n "$HYPR_SIG" ] && [ -S "$rt/hypr/$HYPR_SIG/.socket2.sock" ] && [ -S "$rt/wayland-1" ] && break
        sleep 0.1
    done
    # shellcheck disable=SC2034 # used by record
    HYPR_WL=wayland-1
    # Its "started without start-hyprland" note.
    hyprctl -i "$HYPR_SIG" dismissnotify >/dev/null 2>&1 || true
    # labwc draws its pointer over the capture: park it past the corner.
    WAYLAND_DISPLAY=wayland-0 wlrctl pointer move 4000 4000 2>/dev/null || true
    hyprctl -i "$HYPR_SIG" eval 'hl.monitor({ output = "WAYLAND-1", mode = "1920x1080@60", position = "0x0", scale = 1 })' >"$rt/hypr-eval.log" 2>&1 || true
    sleep 1
    {
        hyprctl -i "$HYPR_SIG" configerrors
        hyprctl -i "$HYPR_SIG" monitors
    } >"$rt/hypr-state.log" 2>&1 || true
    hyprctl -i "$HYPR_SIG" monitors 2>/dev/null | grep -q 'WAYLAND-1' || {
        echo "record: nested Hyprland has no output" >&2
        tail -20 "$rt/hyprland-start.log" >&2
        return 1
    }
}

# The nested Hyprland's look: Spectra's spacing, rounded windows with blur,
# a few windows on fixed workspaces; no XWayland (it would open X sockets),
# no binds (the scenario drives everything), no update or donation notes.
#   hypr_config <file>
hypr_config() {
    cat >"$1" <<'EOF'
hl.monitor({ output = "WAYLAND-1", mode = "1920x1080", position = "0x0", scale = "1" })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
        focus_on_activate = true,
    },
    general = {
        gaps_in = 6,
        gaps_out = 16,
        border_size = 3,
        layout = "dwindle",
    },
    decoration = {
        rounding = 20,
        shadow = { enabled = false },
        blur = { enabled = true, size = 10, passes = 3, contrast = 1.1, popups = true, xray = true },
    },
    animations = { enabled = true },
    -- A software cursor: drawn into the output, so the capture shows it
    -- (a hardware one is a cursor surface on the host). Hidden while idle
    -- or typing; hovering a window does not move the keyboard focus.
    cursor = { no_warps = true, no_hardware_cursors = 1, inactive_timeout = 2.5, hide_on_key_press = true },
    input = { follow_mouse = 0 },
})
hl.curve("wind", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.05 } } })
hl.curve("winIn", { type = "bezier", points = { { 0.1, 1.1 }, { 0.1, 1.1 } } })
hl.curve("winOut", { type = "bezier", points = { { 0.3, -0.3 }, { 0, 1 } } })
hl.animation({ leaf = "windows", enabled = true, speed = 6, bezier = "wind", style = "slide" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 6, bezier = "winIn", style = "slide" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 5, bezier = "winOut", style = "slide" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 5, bezier = "wind", style = "slide" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "wind" })
hl.animation({ leaf = "fade", enabled = true, speed = 10, bezier = "default" })
hl.window_rule({ match = { class = "kitty" }, opacity = "0.9 0.86" })
hl.window_rule({ match = { class = "spectra-music" }, workspace = "2 silent" })
hl.window_rule({ match = { class = "spectra-calendar" }, workspace = "3 silent" })
hl.window_rule({ match = { class = "spectra-vault" }, workspace = "4 silent" })
hl.window_rule({ match = { class = "northwind" }, workspace = "5 silent" })
hl.layer_rule({ match = { namespace = "spectra-(launcher|area-picker)" }, no_anim = true })
-- The preview lock is a layer: unanimated like a real session-lock surface
-- (Hyprland fades a closed layer's last frame out, a second unlock).
hl.layer_rule({ match = { namespace = "spectra-lock-preview" }, no_anim = true })
EOF
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
    . "$(dirname "$(readlink -f "$0")")/../lib/sandbox.sh"
    _jail_root "$@"
fi
