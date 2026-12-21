#!/usr/bin/env bash
# A shell load with a plugin of each tier placed (184: a command module, a QML
# plugin, a process plugin): inside tools/sandbox a
# headless sway (no Xwayland), a fake Hyprland on socat and `spectra shell`
# (the daemon and this tree's shell, QML_IMPORT_PATH set by it) with the
# sample QML plugin in the bar and as a widget, a command module and a process
# plugin beside it. Fails on a QML error in the log or unless all three run.
#   nix develop -c tools/plugins-qml-test/load.sh [seconds]   (a built spectra:
#   SPECTRA_BIN, else $CARGO_TARGET_DIR/debug/spectra, else target/debug/spectra)
set -euo pipefail
. "$(dirname "$(readlink -f "$0")")/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"

here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
secs=${1:-8}
bin=${SPECTRA_BIN:-${CARGO_TARGET_DIR:-$repo/target}/debug/spectra}
[ -x "$bin" ] || {
    echo "plugins-qml-load: no daemon at $bin" >&2
    exit 2
}
rt=$(mktemp -d)

printf 'xwayland disable\noutput HEADLESS-1 resolution 1920x1080\n' >"$rt/sway.conf"
WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1 \
    sway -c "$rt/sway.conf" >"$rt/sway.log" 2>&1 &
sock=
for _ in $(seq 100); do
    sock=$(cd "$XDG_RUNTIME_DIR" && ls wayland-* 2>/dev/null | grep -v lock | head -1) || true
    [ -n "$sock" ] && break
    sleep 0.1
done
[ -n "$sock" ] || {
    echo "plugins-qml-load: sway did not start" >&2
    cat "$rt/sway.log" >&2
    exit 1
}

sig=pl-fake
hypr=$XDG_RUNTIME_DIR/hypr/$sig
mkdir -p "$hypr"
printf '#!/bin/sh\ndd bs=256 count=1 >/dev/null 2>&1\necho "[]"\n' >"$rt/hypr.sh"
chmod +x "$rt/hypr.sh"
socat UNIX-LISTEN:"$hypr/.socket.sock",fork EXEC:"$rt/hypr.sh" 2>/dev/null &
socat UNIX-LISTEN:"$hypr/.socket2.sock",fork SYSTEM:'sleep 600' 2>/dev/null &

# A process plugin: hello, one value, then it waits on its stdin.
cat >"$rt/pp.sh" <<'SH'
#!/bin/sh
echo '{"type":"hello","name":"pp","version":"0.1","api":"1.0"}'
echo '{"type":"state","text":"pp"}'
exec cat >/dev/null
SH
chmod +x "$rt/pp.sh"

cfg=$rt/config.toml
cp "$SPECTRA_CONFIG" "$cfg"
cat >>"$cfg" <<TOML
[bar]
entries = ["workspaces", "plugin:ws-windows", "spacer", "custom:cm", "plugin:pp", "clock"]
[[bar.custom]]
name = "cm"
exec = "echo cm"
[plugins.ws-windows]
src = "$repo/docs/examples/plugins/ws-windows"
[plugins.ws-windows.widget]
position = "top-right"
[plugins.pp]
exec = "$rt/pp.sh"
TOML

WAYLAND_DISPLAY=$sock QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_CONFIG=$cfg \
    HYPRLAND_INSTANCE_SIGNATURE=$sig "$bin" shell --qs "$(command -v qs)" --shell-dir "$repo/shell" \
    >"$rt/shell.log" 2>&1 &
sleep "$secs"

fail=0
state=$("$bin" plugin list --json 2>/dev/null || echo '{}')
for p in ws-windows cm pp; do
    echo "$p: $(jq -c --arg p "$p" '.list[] | select(.name == $p) | {kind, health, reason, slots}' <<<"$state")"
    jq -e --arg p "$p" '.list[] | select(.name == $p) | .health == "running"' <<<"$state" >/dev/null || {
        echo "plugins-qml-load: FAIL $p is not running" >&2
        fail=1
    }
done
log=$(sed 's/\x1b\[[0-9;]*m//g' "$rt/shell.log")
bad=$(grep -E '\.qml:[0-9]+(:[0-9]+)?:|is not a type|is not installed|Type [^ ]+ unavailable|Failed to load|ReferenceError|TypeError|SyntaxError|plugin ' <<<"$log" | grep -v 'fonts\|FontLoader' || true)
if [ -n "$bad" ]; then
    echo "plugins-qml-load: FAIL QML errors:" >&2
    printf '%s\n' "$bad" >&2
    fail=1
fi
grep -q 'Configuration Loaded' <<<"$log" || {
    echo 'plugins-qml-load: FAIL no "Configuration Loaded"' >&2
    grep -v 'ServerNotFoundError\|GlobalShortcut' <<<"$log" | tail -30 >&2
    fail=1
}
[ $fail = 0 ] && echo "plugins-qml-load: ok (the shell and a plugin of each tier loaded, no QML errors in ${secs} s)"
exit $fail
