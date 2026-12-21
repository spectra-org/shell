#!/usr/bin/env bash
# QML plugins live (184 tier 2): inside tools/sandbox a real daemon (temp
# socket and config, a fake Hyprland on socat) and a qs probe that loads
# what the daemon hands over through the real loader (PluginSlot). Four
# plugins: the sample (docs/examples/plugins/ws-windows), one that calls
# run, stream and log, one with a syntax error and one importing
# Quickshell.Io. Checks the health each ends with (`spectra plugin list`),
# the caller's log lines (its commands ran through the daemon), and that a
# restart after a fix loads the broken one. About 30 s.
#   nix develop -c tools/plugins-qml-test/run.sh   (needs a built spectra:
#   SPECTRA_BIN, else $CARGO_TARGET_DIR/debug/spectra, else target/debug/spectra)
set -euo pipefail
. "$(dirname "$(readlink -f "$0")")/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"

here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
bin=${SPECTRA_BIN:-${CARGO_TARGET_DIR:-$repo/target}/debug/spectra}
[ -x "$bin" ] || {
    echo "plugins-qml-test: no daemon at $bin (cargo build -p spectra, or set SPECTRA_BIN)" >&2
    exit 2
}
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "plugins-qml-test: qs not found (run in nix develop or set QS)" >&2
    exit 2
}
rt=$(mktemp -d)
mkdir -p "$rt/cfg" "$rt/plugins"
cp "$here/probe.qml" "$rt/cfg/shell.qml"
ln -s "$repo/shell" "$rt/cfg/shell"

# Plugins beside the config: found without a [plugins.<name>] table.
plugin() { # name, Bar.qml text
    mkdir -p "$rt/plugins/$1"
    printf 'name = "%s"\nversion = "0.1.0"\napi = "1"\nkind = "qml"\n[slots]\nbar = "Bar.qml"\n' "$1" >"$rt/plugins/$1/plugin.toml"
    printf '%s\n' "$2" >"$rt/plugins/$1/Bar.qml"
}
plugin caller 'import QtQuick
import Spectra

Item {
    property var plugin
    Component.onCompleted: {
        plugin.log("api " + Spectra.api);
        plugin.run(["echo", "hi there"], (code, lines, error) => plugin.log("ran " + code + " " + lines.join(",")));
        plugin.stream("echo a; echo b; sleep 60", line => plugin.log("line " + line), null);
    }
}'
plugin syntax 'import QtQuick
Item {'
plugin io 'import QtQuick
import Quickshell.Io
Item {}'

# A fake Hyprland (socat, empty answers): the daemon needs one.
sig=pq-fake
hypr=$XDG_RUNTIME_DIR/hypr/$sig
mkdir -p "$hypr"
printf '#!/bin/sh\ndd bs=256 count=1 >/dev/null 2>&1\necho "[]"\n' >"$rt/hypr.sh"
chmod +x "$rt/hypr.sh"
socat UNIX-LISTEN:"$hypr/.socket.sock",fork EXEC:"$rt/hypr.sh" 2>/dev/null &
socat UNIX-LISTEN:"$hypr/.socket2.sock",fork SYSTEM:'sleep 600' 2>/dev/null &

cfg=$rt/config.toml
cp "$SPECTRA_CONFIG" "$cfg"
cat >>"$cfg" <<TOML
[bar]
entries = ["workspaces", "plugin:ws-windows", "plugin:caller", "plugin:syntax", "plugin:io", "clock"]
[plugins.ws-windows]
src = "$repo/docs/examples/plugins/ws-windows"
[plugins.ws-windows.settings]
max = 3
TOML

SPECTRA_CONFIG=$cfg HYPRLAND_INSTANCE_SIGNATURE=$sig "$bin" daemon >"$rt/daemon.log" 2>&1 &
for _ in $(seq 50); do
    [ -S "$SPECTRA_SOCKET" ] && break
    sleep 0.1
done
[ -S "$SPECTRA_SOCKET" ] || {
    echo "plugins-qml-test: the daemon did not start:" >&2
    tail -20 "$rt/daemon.log" >&2
    exit 1
}
probe() {
    QT_QPA_PLATFORM=offscreen QML_IMPORT_PATH="$repo/tools/gallery/plugin-import" PROBE_SECONDS=$1 \
        "$qs" -p "$rt/cfg/shell.qml" >>"$rt/qs.log" 2>&1
}

fail=0
plugins() { "$bin" plugin list --json; }
check() { # what, jq test
    if plugins | jq -e "$2" >/dev/null; then
        echo "ok:   $1"
    else
        echo "FAIL: $1" >&2
        fail=1
    fi
}
health() { plugins | jq -r ".list[] | select(.name == \"$1\") | \"\(.health): \(.reason)\""; }

check "io is refused before the shell sees it" '(.list[] | select(.name == "io") | .health == "stopped" and (.reason | startswith("refused: Bar.qml:2: imports Quickshell.Io"))) and (.qml | has("io") | not)'
probe 6
for n in ws-windows caller syntax io; do echo "  $n: $(health $n)"; done
check "the sample loads" '.list[] | select(.name == "ws-windows") | .health == "running"'
check "the caller loads" '.list[] | select(.name == "caller") | .health == "running"'
check "a syntax error stops it with the file and line" '.list[] | select(.name == "syntax") | .health == "stopped" and (.reason | test("^bar: Bar.qml:[0-9]+"))'
check "Settings' dot" '.failing'
log=$XDG_STATE_HOME/spectra/plugins/caller.log
for want in "api 1.0" "ran 0 hi there" "line a" "line b"; do
    if grep -qF "$want" "$log"; then echo "ok:   caller.log: $want"; else
        echo "FAIL: caller.log lacks \"$want\"" >&2
        fail=1
    fi
done

printf 'import QtQuick\nItem {}\n' >"$rt/plugins/syntax/Bar.qml"
"$bin" plugin restart syntax
probe 4
echo "  syntax: $(health syntax)"
check "fixed and restarted, it loads" '.list[] | select(.name == "syntax") | .health == "running"'
check "rev bumped" '.qml.syntax.rev == 1'

grep -E "plugin|panicked" "$rt/daemon.log" | sed 's/^/daemon: /' || true
grep -E "plugin |TypeError|ReferenceError" "$rt/qs.log" | sed 's/^/qs: /' || true
[ $fail = 0 ] && echo "plugins-qml-test: ok"
exit $fail
