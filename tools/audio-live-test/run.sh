#!/usr/bin/env bash
# The audio node (197) in a real shell: `spectra shell` on a real Hyprland
# nested in a headless labwc (tools/demo/stage.sh: inside tools/sandbox and a
# device jail), a PRIVATE PipeWire and WirePlumber on the sandbox's runtime
# dir with null nodes only (tools/demo/sound.sh: Speakers, Headphones, a
# Microphone; the jail has no /dev/snd), a fake NetworkManager (fake-radios)
# so the network nodes run too, and a virtual pointer (tools/demo/pointer.py)
# on the nested Hyprland only. Checks the bar's audio item (indicator@1), its
# wheel and middle click, the volume keys (the globals, on the nested
# Hyprland) and the OSD, the mixer popout (stays open while used, switches
# the output, mutes) and `spectra graph`. Every volume, mute and default is
# read back from the private PipeWire (wpctl, pw-metadata). Screenshots and
# logs land in the out dir.
#   nix develop -c tools/audio-live-test/run.sh [out dir under /tmp/claude-$UID]
# AUDIO_SHELL_DIR: another shell tree (default this one's shell/).
# Needs what tools/wifi-live-test needs, plus pipewire, wireplumber, wpctl
# and pw-metadata. No flake check (a render node, user namespaces): run it
# after touching nodes/audio, the bar's indicators or the OSD.
set -Eeuo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
if [ "${SPECTRA_SANDBOX:-}" != 1 ]; then
    AUDIO_HYPRLAND=${AUDIO_HYPRLAND:-$(command -v Hyprland || true)}
    [ -n "$AUDIO_HYPRLAND" ] && AUDIO_HYPRLAND=$(readlink -f "$AUDIO_HYPRLAND")
    export AUDIO_HYPRLAND
    # The tools the sandbox's PATH may lack, from the flake's nixpkgs.
    missing=()
    for t in labwc wlr-randr wtype grim; do command -v "$t" >/dev/null || missing+=("nixpkgs#$t"); done
    for t in pipewire wpctl; do command -v "$t" >/dev/null || missing+=("nixpkgs#$t"); done
    command -v wireplumber >/dev/null || missing+=("nixpkgs#wireplumber")
    [ -n "${DEMO_VPTR_XML:-}" ] || missing+=("nixpkgs#wlr-protocols")
    if [ ${#missing[@]} -gt 0 ]; then
        for p in $(nix build --no-link --print-out-paths --inputs-from "$repo" "${missing[@]}"); do
            [ -d "$p/bin" ] && PATH=$p/bin:$PATH
            [ -f "$p/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml" ] &&
                export DEMO_VPTR_XML=$p/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml
        done
        export PATH
    fi
fi
. "$repo/tools/lib/sandbox.sh"
sandbox_reexec "$0" "$@"
args=("$@")
out=${1:-$(mktemp -d)}
. "$repo/tools/demo/stage.sh"
node=
for n in /dev/dri/renderD*; do
    [ -e "$n" ] && node=$n && break
done
jail_reexec "$node" "$(readlink -f "$0")" "${args[@]}"
mkdir -p "$out"
rt=$XDG_RUNTIME_DIR
target=${CARGO_TARGET_DIR:-$repo/target}
bin=${SPECTRA_BIN:-$target/debug/spectra}
fake=${FAKE_RADIOS:-$target/debug/examples/fake-radios}
hypr=${AUDIO_HYPRLAND:-}
for b in "$bin" "$fake" "$hypr"; do
    [ -x "$b" ] || {
        echo "audio-live: missing ${b:-Hyprland} (cargo build; cargo build -p spectra-radios --example fake-radios)" >&2
        exit 2
    }
done
PATH=$(dirname "$bin"):$PATH
export PATH LANG=C.UTF-8 LC_ALL=C.UTF-8 SPECTRA_FONT_DIR=$repo/shell/assets/fonts

fail=0
bad() {
    echo "audio-live: FAIL $*" >&2
    fail=1
}
ok() { echo "audio-live: ok $*"; }
logs() {
    cp "$rt"/*.log "$out/" 2>/dev/null || true
    cp "$rt"/hypr/*/hyprland.log "$out/" 2>/dev/null || true
}
trap 'echo "audio-live: failed: $BASH_COMMAND" >&2; logs' ERR

# Never the session's PipeWire: the runtime dir must be tools/sandbox's own
# tmpfs over /run/user/$UID (the last mount there wins), with no PipeWire
# socket in it yet.
rtfs=$(awk -v m="$rt" '$5 == m { for (i = 7; i <= NF; i++) if ($i == "-") { f = $(i + 1) " " $(i + 2) } } END { print f }' /proc/self/mountinfo)
if [ "$rtfs" != "tmpfs sandbox" ] || [ -e "$rt/pipewire-0" ]; then
    echo "audio-live: $rt is not the sandbox's private runtime dir ($rtfs); refusing to start PipeWire" >&2
    exit 1
fi
# Every wpctl and pw-metadata of the scenario goes through this.
pw() {
    [ "$XDG_RUNTIME_DIR" = "$rt" ] && [ -z "${PIPEWIRE_REMOTE:-}" ] && [ -S "$rt/pipewire-0" ] || {
        echo "audio-live: refusing $1: not the private PipeWire" >&2
        return 1
    }
    "$@"
}
. "$repo/tools/demo/sound.sh"
# WirePlumber's own logs stay here, not in the session's journal.
export PIPEWIRE_LOG_SYSTEMD=false
sound_up "$rt"
# The demo profile has no default-node policy (among null nodes it does not
# follow a chosen default), so this plays its apply hook: a new
# default.configured.* (what Spectra writes, Pipewire.preferredDefault*)
# becomes the default.
pw pw-metadata -m -n default 0 2>/dev/null | while read -r line; do
    case $line in
    *"key:'default.configured.audio."*)
        k=${line#*key:\'default.configured.} k=${k%%\'*}
        v=${line#*value:\'} v=${v%\' type*}
        pw-metadata -n default 0 "default.$k" "$v" Spa:String:JSON >/dev/null 2>&1
        ;;
    esac
done &
sleep 0.5
for key in audio.sink:demo-speakers audio.source:demo-microphone; do
    pw pw-metadata -n default 0 "default.configured.${key%%:*}" "{ \"name\": \"${key#*:}\" }" Spa:String:JSON >/dev/null
done
sleep 0.5
pw wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.45
pw wpctl set-volume @DEFAULT_AUDIO_SOURCE@ 0.7

# The fake NetworkManager on a private system bus (no service activation).
cat >"$rt/system.conf" <<XML
<busconfig>
  <type>system</type>
  <listen>unix:path=$rt/system_bus</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
XML
dbus-daemon --config-file="$rt/system.conf" --nofork --nopidfile >"$rt/bus.log" 2>&1 &
for _ in $(seq 50); do
    [ -S "$rt/system_bus" ] && break
    sleep 0.1
done
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$rt/system_bus
"$fake" >"$rt/fake.log" 2>&1 &

host_up "$rt" "$node"
cat >"$rt/hyprland.lua" <<'EOF'
hl.monitor({ output = "WAYLAND-1", mode = "1920x1080", position = "0x0", scale = "1" })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0 },
    animations = { enabled = false },
    cursor = { no_hardware_cursors = 1 },
})
hl.layer_rule({ match = { namespace = "spectra-bar-popout" }, no_anim = true })
EOF
hypr_up "$rt" "$hypr" "$rt/hyprland.lua"
export WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG
hc() { hyprctl -i "$HYPR_SIG" "$@"; }

printf '\n[bar]\nentries = ["audio", "status", "spacer"]\n\n[welcome]\nenable = false\n' >>"$SPECTRA_CONFIG"
sound_config "$SPECTRA_CONFIG"
QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_NODES=$repo/nodes \
    "$bin" shell --shell-dir "${AUDIO_SHELL_DIR:-$repo/shell}" >"$rt/shell.log" 2>&1 &
for _ in $(seq 150); do
    hc layers -j 2>/dev/null | grep -q '"spectra-bar"' && break
    sleep 0.2
done
sleep 3
. "$repo/tools/demo/pointer.sh"
pointer_up "$rt"
wtype -s 3600000 -k Shift_L >/dev/null 2>&1 &
sleep 0.5
shot() { grim "$out/$1.png"; }

bar=$(hc layers -j | python3 -c '
import json, sys
for mon in json.load(sys.stdin).values():
    for lvl in mon["levels"].values():
        for l in lvl:
            if l["namespace"] == "spectra-bar":
                print(l["x"], l["y"], l["w"], l["h"])
')
read -r bx by _ _ <<<"$bar"
[ "$bx,$by" = 0,0 ] || {
    echo "audio-live: the bar is at $bx,$by, not on the left edge" >&2
    exit 1
}
. "$here/scenario.sh"
scenario

logs
if [ "$fail" = 0 ]; then echo "audio-live: ok ($out)"; else echo "audio-live: logs and shots in $out" >&2; fi
exit "$fail"
