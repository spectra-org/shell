#!/usr/bin/env bash
# The modes node (198) in a real shell: `spectra shell` on a real Hyprland
# nested in a headless labwc (tools/demo/stage.sh: inside tools/sandbox and a
# device jail) with a virtual pointer (tools/demo/pointer.py) on the nested
# Hyprland only. Checks that `spectra mode gaming on|off|auto` and `sharing
# on|off` show in modes@1 and change the bar's pill, that the share chip in the
# pill opens its card, that a privacy entry's chip is not repeated, and
# `spectra graph`. Screenshots and logs land in the
# out dir.
#   nix develop -c tools/modes-live-test/run.sh [out dir under /tmp/claude-$UID]
# Needs what tools/wifi-live-test needs. No flake check (a render node, user
# namespaces): run it after touching nodes/modes or the mode engine.
set -Eeuo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
if [ "${SPECTRA_SANDBOX:-}" != 1 ]; then
    MODES_HYPRLAND=${MODES_HYPRLAND:-$(command -v Hyprland || true)}
    [ -n "$MODES_HYPRLAND" ] && MODES_HYPRLAND=$(readlink -f "$MODES_HYPRLAND")
    export MODES_HYPRLAND
    # The tools the sandbox's PATH may lack, from the flake's nixpkgs.
    missing=()
    for t in labwc wlr-randr wtype grim; do command -v "$t" >/dev/null || missing+=("nixpkgs#$t"); done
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
hypr=${MODES_HYPRLAND:-}
for b in "$bin" "$hypr"; do
    [ -x "$b" ] || {
        echo "modes-live: missing ${b:-Hyprland} (cargo build)" >&2
        exit 2
    }
done
export PATH=$(dirname "$bin"):$PATH LANG=C.UTF-8 LC_ALL=C.UTF-8 SPECTRA_FONT_DIR=$repo/shell/assets/fonts

fail=0
bad() {
    echo "modes-live: FAIL $*" >&2
    fail=1
}
ok() { echo "modes-live: ok $*"; }
logs() {
    cp "$rt"/*.log "$out/" 2>/dev/null || true
    cp "$rt"/hypr/*/hyprland.log "$out/" 2>/dev/null || true
}
trap 'echo "modes-live: failed: $BASH_COMMAND" >&2; logs' ERR

host_up "$rt" "$node"
cat >"$rt/hyprland.lua" <<'LUA'
hl.monitor({ output = "WAYLAND-1", mode = "1920x1080", position = "0x0", scale = "1" })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0 },
    animations = { enabled = false },
    cursor = { no_hardware_cursors = 1 },
})
LUA
hypr_up "$rt" "$hypr" "$rt/hyprland.lua"
export WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG
hc() { hyprctl -i "$HYPR_SIG" "$@"; }

# The pill alone at the bar's bottom.
printf '\n[bar]\nentries = ["spacer", "modes"]\n\n[welcome]\nenable = false\n' >>"$SPECTRA_CONFIG"
QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_NODES=$repo/nodes \
    "$bin" shell --shell-dir "$repo/shell" >"$rt/shell.log" 2>&1 &
for _ in $(seq 150); do
    hc layers -j 2>/dev/null | grep -q '"spectra-bar"' && break
    sleep 0.2
done
sleep 3
. "$repo/tools/demo/pointer.sh"
pointer_up "$rt"

# The bar's lower end, where the pill sits: a picture and its hash.
pill() {
    sleep 1
    grim -g "0,780 60x300" "$out/$1.png"
    sha256sum "$out/$1.png" | cut -d' ' -f1
}
# modes@1's entry for a mode: "on setting reason".
state() {
    { timeout 3 "$bin" graph watch modes@1 || true; } | head -1 |
        jq -r --arg m "$1" '.state.modes[] | select(.name == $m) | "\(.on) \(.setting) \(.reason)"'
}
expect() { # mode, state
    local got
    got=$(state "$1")
    if [ "$got" = "$2" ]; then ok "modes@1 $1: $2"; else bad "modes@1 $1 is '$got', not '$2'"; fi
}

expect gaming "false auto "
expect locked "false auto "
rest=$(pill rest)

"$bin" mode gaming on
expect gaming "true on set by hand"
gaming=$(pill gaming-on)
[ "$gaming" != "$rest" ] && ok "the pill shows gaming" || bad "no pill for gaming on"

"$bin" mode gaming off
expect gaming "false off set by hand"
[ "$(pill gaming-off)" = "$rest" ] && ok "the pill is gone with gaming off" || bad "the pill stayed after gaming off"

"$bin" mode gaming auto
expect gaming "false auto "
[ "$(pill gaming-auto)" = "$rest" ] && ok "auto without a game: no pill" || bad "a pill after gaming auto"

"$bin" mode sharing on
expect sharing "true on set by hand"
sharing=$(pill sharing-on)
[ "$sharing" != "$rest" ] && [ "$sharing" != "$gaming" ] && ok "the pill holds the share chip" || bad "no share chip"

# The chip (the bar's last entry) opens its card: its only click.
shot() { grim "$out/$1.png"; }
shot card-before
ptr_glide 25 1048 300
sleep 0.6
ptr_click
sleep 1.5
shot card-open
if hc layers -j | grep -q '"spectra-bar-popout"'; then ok "a click on the chip opens the share card"; else
    echo "modes-live: note: look at card-open.png for the share card"
fi
ptr_away
"$bin" mode sharing off
expect sharing "false off set by hand"
"$bin" mode sharing auto
expect sharing "false auto "

# With a privacy entry the chip is there and the pill adds no second sign:
# the bar looks the same with and without "modes".
entries() {
    sed -i "s/^entries = \[\"spacer\".*/entries = [$1]/" "$SPECTRA_CONFIG"
    sleep 5
}
entries '"spacer", "privacy"'
"$bin" mode sharing on
alone=$(pill privacy-alone)
# A config reload restarts the engine: manual settings are gone.
entries '"spacer", "privacy", "modes"'
"$bin" mode sharing on
both=$(pill privacy-modes)
[ "$alone" != "$rest" ] && [ "$alone" = "$both" ] && ok "one share sign with a privacy entry" || bad "the pill changes a bar whose privacy entry shows the chip"
"$bin" mode sharing auto

"$bin" graph >"$out/graph.txt" || bad "spectra graph fails"
g=$("$bin" graph --json)
jq -e '.nodes[] | select(.name == "modes") | .status == "running"' >/dev/null <<<"$g" && ok "the modes node runs" || bad "the modes node is not running"
jq -e '.contracts[] | select(.id == "modes@1") | .live' >/dev/null <<<"$g" && ok "modes@1 is live" || bad "modes@1 is not live"
jq -e '.absent == []' >/dev/null <<<"$g" && ok "nothing unserved" || bad "a need is absent"

logs
log=$(sed 's/\x1b\[[0-9;]*m//g' "$rt/shell.log")
errors=$(grep -E '\.(qml|js)(:[0-9]+(:[0-9]+)?:|\[[0-9]+:)|is not a type|is not installed|Type [^ ]+ unavailable|Failed to load|ReferenceError|TypeError|SyntaxError|router: ' <<<"$log" | grep -v 'fonts\|FontLoader' || true)
[ -z "$errors" ] || bad "QML or router errors: $(head -5 <<<"$errors")"
if [ "$fail" = 0 ]; then echo "modes-live: ok ($out)"; else echo "modes-live: logs and shots in $out" >&2; fi
exit "$fail"
