#!/usr/bin/env bash
# The brightness node (197) in a real shell: `spectra shell` on a real
# Hyprland nested in a headless labwc (tools/demo/stage.sh: inside
# tools/sandbox and a device jail), with FAKE lights only: a temp sysfs tree
# (SPECTRA_SYSFS: a panel and a keyboard backlight), fake ddcutil and
# brightnessctl first on PATH, a fake logind (fake-radios, on a private
# system bus) for the writes, and a virtual pointer (tools/demo/pointer.py).
# Checks the brightness and keyboard backlight keys (the globals, on the
# nested Hyprland), the OSD and its wheel, another tool's write to the panel,
# the CLI and `spectra graph`; every write is read back from the fakes.
# Screenshots and logs land in the out dir.
#   nix develop -c tools/brightness-live-test/run.sh [out dir under /tmp/claude-$UID]
# Needs what tools/wifi-live-test needs. No flake check (a render node, user
# namespaces): run it after touching nodes/brightness, crates/brightness or
# the OSD.
set -Eeuo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
if [ "${SPECTRA_SANDBOX:-}" != 1 ]; then
    BRIGHTNESS_HYPRLAND=${BRIGHTNESS_HYPRLAND:-$(command -v Hyprland || true)}
    [ -n "$BRIGHTNESS_HYPRLAND" ] && BRIGHTNESS_HYPRLAND=$(readlink -f "$BRIGHTNESS_HYPRLAND")
    export BRIGHTNESS_HYPRLAND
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
fake=${FAKE_RADIOS:-$target/debug/examples/fake-radios}
hypr=${BRIGHTNESS_HYPRLAND:-}
for b in "$bin" "$fake" "$hypr"; do
    [ -x "$b" ] || {
        echo "brightness-live: missing ${b:-Hyprland} (cargo build; cargo build -p spectra-radios --example fake-radios)" >&2
        exit 2
    }
done
export LANG=C.UTF-8 LC_ALL=C.UTF-8 SPECTRA_FONT_DIR=$repo/shell/assets/fonts

fail=0
bad() {
    echo "brightness-live: FAIL $*" >&2
    fail=1
}
ok() { echo "brightness-live: ok $*"; }
logs() {
    cp "$rt"/*.log "$out/" 2>/dev/null || true
    cp "$rt"/hypr/*/hyprland.log "$out/" 2>/dev/null || true
}
trap 'echo "brightness-live: failed: $BASH_COMMAND" >&2; logs' ERR

# The fake lights: a panel at half, a keyboard backlight at 1 of 2, and one
# external monitor (the nested output) at 60 % behind a fake ddcutil.
panel=$rt/sys/class/backlight/intel_backlight
kbd=$rt/sys/class/leds/tpacpi::kbd_backlight
mkdir -p "$panel" "$kbd" "$rt/fakebin"
echo 12000 >"$panel/brightness"
echo 12000 >"$panel/actual_brightness"
echo 24000 >"$panel/max_brightness"
echo 1 >"$kbd/brightness"
echo 2 >"$kbd/max_brightness"
echo 60 >"$rt/ddc.value"
: >"$rt/ddc.log"
cat >"$rt/fakebin/ddcutil" <<SH
#!/bin/sh
echo "\$*" >>"$rt/ddc.log"
case "\$*" in
"detect --brief") printf 'Display 1\n   I2C bus:  /dev/i2c-99\n   DRM connector: card1-WAYLAND-1\n' ;;
"--bus 99 getvcp 10 --brief") echo "VCP 10 C \$(cat "$rt/ddc.value") 100" ;;
"--bus 99 setvcp 10 "*) echo "\$5" >"$rt/ddc.value" ;;
*) exit 1 ;;
esac
SH
cat >"$rt/fakebin/brightnessctl" <<SH
#!/bin/sh
echo "brightnessctl \$*" >>"$rt/ddc.log"
exit 1
SH
chmod +x "$rt/fakebin/ddcutil" "$rt/fakebin/brightnessctl"
export SPECTRA_SYSFS=$rt/sys PATH=$rt/fakebin:$(dirname "$bin"):$PATH
# Never the real ones: they write to monitors and backlights.
for c in ddcutil brightnessctl; do
    [ "$(command -v "$c")" = "$rt/fakebin/$c" ] || {
        echo "brightness-live: $c is not the fake; refusing to start" >&2
        exit 1
    }
done

# The fake logind (and NetworkManager) on a private system bus (no service
# activation).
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
hl.monitor({ output = "eDP-1", mode = "1920x1080", position = "1920x0", scale = "1" })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0 },
    animations = { enabled = false },
    cursor = { no_hardware_cursors = 1 },
})
EOF
hypr_up "$rt" "$hypr" "$rt/hyprland.lua"
export WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG
hc() { hyprctl -i "$HYPR_SIG" "$@"; }

# The sandbox turns brightness off: on again, against the fakes above.
sed -i '/^\[brightness\]$/{n;s/enable = false/enable = true/}' "$SPECTRA_CONFIG"
grep -A1 '^\[brightness\]$' "$SPECTRA_CONFIG" | grep -q 'enable = true'
printf '\n[bar]\nentries = ["spacer"]\n\n[welcome]\nenable = false\n\n[compat]\ncaelestia_shortcuts = true\n' >>"$SPECTRA_CONFIG"
QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_NODES=$repo/nodes \
    "$bin" shell --shell-dir "$repo/shell" >"$rt/shell.log" 2>&1 &
for _ in $(seq 150); do
    hc layers -j 2>/dev/null | grep -q '"spectra-bar"' && break
    sleep 0.2
done
sleep 3
. "$repo/tools/demo/pointer.sh"
pointer_up "$rt"
shot() { grim "$out/$1.png"; }

. "$here/scenario.sh"
scenario

logs
log=$(sed 's/\x1b\[[0-9;]*m//g' "$rt/shell.log")
# The displays layer warns of a binding loop when a monitor is hotplugged (not
# brightness's).
errors=$(grep -E '\.(qml|js)(:[0-9]+(:[0-9]+)?:|\[[0-9]+:)|is not a type|is not installed|Type [^ ]+ unavailable|Failed to load|ReferenceError|TypeError|SyntaxError|router: ' <<<"$log" | grep -v 'fonts\|FontLoader\|designs/minimal/displays/' || true)
[ -z "$errors" ] || bad "QML or router errors: $(head -5 <<<"$errors")"
if [ "$fail" = 0 ]; then echo "brightness-live: ok ($out)"; else echo "brightness-live: logs and shots in $out" >&2; fi
exit "$fail"
