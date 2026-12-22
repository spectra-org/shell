#!/usr/bin/env bash
# A plugin's places (185) with the example plugins (the plugins repo): the
# whole shell on a headless sway (tools/sandbox, a fake Hyprland). The
# launcher's commands mode lists the plugins' commands (vpn-switch's
# announced "Connect …", its fixed "Disconnect VPN", git-repos' pick list,
# disk-usage's "Open disk usage"); a click runs one; `spectra plugin run`
# opens disk-usage's window (its folders from a fake du); git-repos' pick
# list; Settings › Plugins with the examples' declared settings (world-clock
# with a refused zone). df and du are fakes on the plugin's PATH.
# Screenshots of each step go to the output dir: look at them.
#   nix develop -c tools/plugins-qml-test/places.sh <outdir> <plugins repo>
#   (GIT_BIN: a git, when the dev shell has none)
set -euo pipefail
. "$(dirname "$(readlink -f "$0")")/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"

here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
out=${1:?usage: places.sh <outdir> <plugins repo>}
ex=$(cd "${2:?usage: places.sh <outdir> <plugins repo>}" && pwd)
mkdir -p "$out"
bin=${SPECTRA_BIN:-${CARGO_TARGET_DIR:-$repo/target}/debug/spectra}
[ -x "$bin" ] || {
    echo "plugins-places: no daemon at $bin" >&2
    exit 2
}
rt=$(mktemp -d)
trap 'cp "$rt"/*.log "$out"/ 2>/dev/null || true; cp "$XDG_STATE_HOME"/spectra/plugins/*.log "$out"/ 2>/dev/null || true' EXIT
. "$here/lib.sh"
start_sway "$rt" || exit 1
sig=pl-fake
start_fake_hyprland "$rt" "$sig"

# Fakes: made-up disks and folders, never the host's.
mkdir -p "$rt/bin" "$rt/repos/shell"
cat >"$rt/bin/df" <<'SH'
#!/bin/sh
echo "Type 1B-blocks Used Mounted"
echo "btrfs 1979120929792 1227054976000 /"
echo "ext4 4000787030016 3280645365760 /mnt/games"
echo "vfat 1071644672 225045217 /boot"
SH
cat >"$rt/bin/du" <<'SH'
#!/bin/sh
d=$(eval echo \${$#})
d=${d%/}
printf '687194767360\t%s/home\n195421011968\t%s/nix\n19327352832\t%s/var\n4294967296\t%s/usr\n1009259659264\t%s\n' "$d" "$d" "$d" "$d" "$d"
SH
chmod +x "$rt/bin/df" "$rt/bin/du"
# git-repos needs git: GIT_BIN's folder, else the dev shell's.
gitdir=$(dirname "${GIT_BIN:-$(command -v git)}")
PATH=$gitdir:$PATH git -C "$rt/repos/shell" init -q
touch "$rt/repos/shell/new-file"

cfg=$rt/config.toml
cp "$SPECTRA_CONFIG" "$cfg"
cat >>"$cfg" <<TOML
[welcome]
enable = false
[bar]
entries = ["plugin:disk-usage", "plugin:vpn-switch", "plugin:git-repos", "plugin:world-clock", "spacer", "clock"]
[plugins.disk-usage]
src = "$ex/disk-usage"
env = { PATH = "$rt/bin:/run/current-system/sw/bin:$PATH" }
[plugins.vpn-switch]
src = "$ex/vpn-switch"
settings = { connect_seconds = 0 }
[plugins.git-repos]
src = "$ex/git-repos"
env = { PATH = "$gitdir:$PATH" }
settings = { root = "$rt/repos", depth = 2, terminal = "true" }
[plugins.world-clock]
src = "$ex/world-clock"
[plugins.world-clock.settings]
zones = [
  { label = "Tokyo", short = "TYO", tz = "Asia/Tokyo" },
  { label = "New York", short = "NEWYORK", tz = "America/New_York" },
]
TOML

WAYLAND_DISPLAY=$sock QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_CONFIG=$cfg \
    HYPRLAND_INSTANCE_SIGNATURE=$sig "$bin" shell --qs "$(command -v qs)" --shell-dir "$repo/shell" \
    >"$rt/shell.log" 2>&1 &

logs=$XDG_STATE_HOME/spectra/plugins
fail=0
shot() { WAYLAND_DISPLAY=$sock grim "$out/$1.png"; }
ipc() { WAYLAND_DISPLAY=$sock qs ipc -p "$repo/shell/shell.qml" call "$@" >"$rt/ipc.log" 2>&1 || {
    echo "FAIL: ipc $*: $(cat "$rt/ipc.log")" >&2
    fail=1
}; }
mkfifo "$rt/pointer"
WAYLAND_DISPLAY=$sock python3 "$here/pointer.py" "$rt" <"$rt/pointer" >"$rt/pointer.log" 2>&1 &
exec 3>"$rt/pointer"
click() { # x y
    echo "move $1 $2" >&3
    sleep 0.3
    echo click >&3
    sleep 0.2
}
plist() { "$bin" plugin list --json 2>/dev/null || true; }
wait_for() { # what, command…: up to 20 s for it to succeed
    local what=$1
    shift
    for _ in $(seq 200); do
        "$@" >/dev/null 2>&1 && {
            echo "ok:   $what"
            return 0
        }
        sleep 0.1
    done
    echo "FAIL: $what" >&2
    fail=1
}
has_log() { grep -qF "$2" "$logs/$1.log"; }
commands() { plist | jq -e "[.commands[] | .plugin + \":\" + .id] | index(\"$1\")"; }

wait_for "vpn-switch announced its commands" commands vpn-switch:connect-work
wait_for "disk-usage's command" commands disk-usage:open
wait_for "git-repos' pick list command" commands git-repos:open
wait_for "a refused setting is a warning" sh -c "\"$bin\" plugin list --json | jq -e '.list[] | select(.name == \"world-clock\") | .reason | test(\"zones\")'"
sleep 2

ipc launcher search ">"
sleep 1.5
shot 1-commands
ipc launcher search ">con"
sleep 1.5
shot 2-commands-con
ipc launcher search "connect"
sleep 1.5
shot 3-apps-hint

# The first row of ">connect work" (the bottom drawer: the field at the
# bottom, the best match right above it).
ipc launcher search ">connect work"
sleep 1.5
shot 4-before-run
read -r x y < <(printf '960 %s\n' "${ROW_Y:-955}")
click "$x" "$y"
wait_for "a click on Connect Work reached the program" has_log vpn-switch "connected to Work"
sleep 1
shot 5-connected

"$bin" plugin run disk-usage open
wait_for "the window's du ran" has_log disk-usage "du /"
sleep 2
shot 6-window

"$bin" plugin run git-repos open
sleep 2
shot 7-pick-list
ipc launcher toggle
sleep 0.5

"$bin" settings plugins >/dev/null
sleep 2
shot 8-settings
# The plugin list's rows (the settings window centred on 1920x1080).
for p in git-repos:396 vpn-switch:448 world-clock:500; do
    click 823 "${p#*:}"
    sleep 1
    shot "9-settings-${p%%:*}"
done
exit $fail
