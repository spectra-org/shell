#!/usr/bin/env bash
# A shell load with every combination of a plugin placed (184): inside
# tools/sandbox a headless sway (no Xwayland), a fake Hyprland on socat and
# `spectra shell` (the daemon and this tree's shell, QML_IMPORT_PATH set by
# it) with a look alone (the sample, in the bar and as a widget), an
# interval program (docs' free-space, and a [[bar.custom]]), a running
# program and a program with a look (docs' counter). Fails on a QML error in
# the log or unless all of them run.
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

. "$here/lib.sh"
start_sway "$rt" || exit 1
sig=pl-fake
start_fake_hyprland "$rt" "$sig"

# A running program: hello, one value, then it waits on its stdin.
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
entries = ["workspaces", "plugin:ws-windows", "spacer", "custom:cm", "plugin:pp", "plugin:free-space", "plugin:counter", "clock"]
[[bar.custom]]
name = "cm"
exec = "echo cm"
[plugins.ws-windows]
src = "$repo/docs/examples/plugins/ws-windows"
[plugins.ws-windows.widget]
position = "top-right"
[plugins.pp]
exec = "$rt/pp.sh"
[plugins.free-space]
src = "$repo/docs/examples/plugins/free-space"
[plugins.counter]
src = "$repo/docs/examples/plugins/counter"
settings = { start = 3 }
TOML

WAYLAND_DISPLAY=$sock QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_CONFIG=$cfg \
    HYPRLAND_INSTANCE_SIGNATURE=$sig "$bin" shell --qs "$(command -v qs)" --shell-dir "$repo/shell" \
    >"$rt/shell.log" 2>&1 &
sleep "$secs"

fail=0
state=$("$bin" plugin list --json 2>/dev/null || echo '{}')
for p in ws-windows cm pp free-space counter; do
    echo "$p: $(jq -c --arg p "$p" '.list[] | select(.name == $p) | {program, look, health, reason, slots}' <<<"$state")"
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
[ $fail = 0 ] && echo "plugins-qml-load: ok (the shell and every combination of a plugin loaded, no QML errors in ${secs} s)"
exit $fail
