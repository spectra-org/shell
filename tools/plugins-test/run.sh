#!/usr/bin/env bash
# Command modules live (184): inside tools/sandbox a real daemon on the temp
# socket with notifications on the sandbox's private bus and a fake stream
# module (a shell script, no real VPN). It checks the stream's value, a click
# (on_click, then the next line), the menu, a crash that hides the module
# (state.plugins.modules empty) and backs off until it stops, the one
# notice with its "Open log" action (pressed: a fake xdg-open gets the log),
# Settings' status (`spectra plugin list`), and a restart by hand.
# Takes about two minutes (the backoff waits 1, 5, 10, 30 and 60 s).
#   nix develop -c tools/plugins-test/run.sh   (needs a built spectra: SPECTRA_BIN,
#   else $CARGO_TARGET_DIR/debug/spectra, else target/debug/spectra)
set -euo pipefail
. "$(dirname "$(readlink -f "$0")")/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"

repo=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)
bin=${SPECTRA_BIN:-${CARGO_TARGET_DIR:-$repo/target}/debug/spectra}
[ -x "$bin" ] || {
    echo "plugins-test: no daemon at $bin (cargo build -p spectra, or set SPECTRA_BIN)" >&2
    exit 2
}
rt=$(mktemp -d)
mkdir -p "$rt/bin"
echo home >"$rt/now"
# The module: a value per change of $rt/now; exits 1 while $rt/crash exists.
cat >"$rt/bin/fake-vpn" <<SH
#!/bin/sh
last=
while :; do
    if [ -e "$rt/crash" ]; then echo "fake-vpn: crashed on purpose" >&2; exit 1; fi
    cur=\$(cat "$rt/now")
    if [ "\$cur" != "\$last" ]; then
        printf '{"text":"%s","icon":"vpn_lock","tooltip":"fake","state":"on"}\n' "\$cur"
        last=\$cur
    fi
    sleep 0.2
done
SH
printf '#!/bin/sh\necho "$@" >>"%s/opened"\n' "$rt" >"$rt/bin/xdg-open"
chmod +x "$rt/bin/fake-vpn" "$rt/bin/xdg-open"

# A fake Hyprland (socat, empty answers): the daemon needs one.
sig=pt-fake
hypr=$XDG_RUNTIME_DIR/hypr/$sig
mkdir -p "$hypr"
cat >"$rt/hypr.sh" <<'SH'
#!/bin/sh
dd bs=256 count=1 >/dev/null 2>&1
echo '[]'
SH
chmod +x "$rt/hypr.sh"
socat UNIX-LISTEN:"$hypr/.socket.sock",fork EXEC:"$rt/hypr.sh" 2>/dev/null &
socat UNIX-LISTEN:"$hypr/.socket2.sock",fork SYSTEM:'sleep 600' 2>/dev/null &

cfg=$rt/config.toml
sed '/^\[notifications\]/,/^enable/d' "$SPECTRA_CONFIG" >"$cfg"
cat >>"$cfg" <<TOML
[notifications]
enable = true
[bar]
entries = ["workspaces", "custom:vpn", "clock"]
[[bar.custom]]
name = "vpn"
exec = "fake-vpn"
mode = "stream"
on_click = "echo work > $rt/now"
menu = "printf '{\"label\":\"home\",\"checked\":true,\"exec\":\"echo home > $rt/now\"}\\\\n'"
private = true
TOML

PATH=$rt/bin:$PATH SPECTRA_CONFIG=$cfg HYPRLAND_INSTANCE_SIGNATURE=$sig "$bin" daemon >"$rt/daemon.log" 2>&1 &
for _ in $(seq 50); do
    [ -S "$SPECTRA_SOCKET" ] && break
    sleep 0.1
done
[ -S "$SPECTRA_SOCKET" ] || {
    echo "plugins-test: the daemon did not start:" >&2
    tail -20 "$rt/daemon.log" >&2
    exit 1
}

fail=0
plugins() { "$bin" plugin list --json; }
# Waits up to $2 s for the jq test $1 on state.plugins.
until_state() {
    for _ in $(seq $((${2:-5} * 5))); do
        plugins | jq -e "$1" >/dev/null 2>&1 && return 0
        sleep 0.2
    done
    echo "plugins-test: FAIL (never) $1" >&2
    plugins | jq -c . >&2
    fail=1
}
send() { printf '%s\n' "$1" | socat - UNIX-CONNECT:"$SPECTRA_SOCKET" >/dev/null 2>&1 || true; }
sendw() { (
    sleep 0.3
    printf '%s\n' "$1"
    sleep 0.5
) | socat - UNIX-CONNECT:"$SPECTRA_SOCKET" >/dev/null 2>&1 || true; }

until_state '.modules.vpn.text == "home" and .list[0].health == "running"'
echo "stream:  $(plugins | jq -c '.modules.vpn | {text, state, private, actions, menu}')"
sendw '{"type":"plugin","op":"click","name":"vpn"}'
until_state '.modules.vpn.text == "work"'
echo "click:   $(plugins | jq -c '.modules.vpn.text')"
sendw '{"type":"plugin","op":"menu","name":"vpn"}'
until_state '.modules.vpn.rows[0].label == "home"'
sendw '{"type":"plugin","op":"pick","name":"vpn","row":0}'
until_state '.modules.vpn.text == "home"'
echo "menu:    $(plugins | jq -c '.modules.vpn.rows')"

touch "$rt/crash"
until_state '.list[0].health == "backing_off" and (.modules | has("vpn") | not)'
echo "crash:   $(plugins | jq -c '.list[0] | {health, reason, tries, retry_s}')"
until_state '.list[0].health == "stopped" and .failing' 150
echo "stopped: $("$bin" plugin list)"
hist=$( (
    sleep 0.3
    echo '{"type":"history"}'
    sleep 0.7
) | socat - UNIX-CONNECT:"$SPECTRA_SOCKET" | grep '"type":"history"' | tail -1 | jq -c .items)
id=$(printf '%s' "$hist" | jq -r '[.[] | select(.summary == "Plugin vpn stopped")] | if length == 1 then .[0].id else "none \(length)" end' 2>/dev/null || echo none)
case $id in none*)
    echo "plugins-test: FAIL one notice expected ($id): $hist" >&2
    fail=1
    ;;
*)
    echo "notice:  $(printf '%s' "$hist" | jq -c '.[] | select(.summary == "Plugin vpn stopped") | {summary, actions}')"
    sendw "{\"type\":\"invoke\",\"id\":$id,\"action\":\"log\"}"
    sleep 0.5
    if grep -q "plugins/vpn.log" "$rt/opened" 2>/dev/null; then
        echo "log:     xdg-open $(cat "$rt/opened")"
    else
        echo "plugins-test: FAIL Open log did not run xdg-open" >&2
        fail=1
    fi
    ;;
esac
grep -q "giving up" "$XDG_STATE_HOME/spectra/plugins/vpn.log" || {
    echo "plugins-test: FAIL the log lacks 'giving up'" >&2
    fail=1
}

rm "$rt/crash"
"$bin" plugin restart vpn
until_state '.list[0].health == "running" and .modules.vpn.text == "home" and (.failing | not)'
echo "restart: $("$bin" plugin list)"
grep -E "plugins|panicked" "$rt/daemon.log" | sed 's/^/daemon: /' || true
[ $fail = 0 ] && echo "plugins-test: ok"
exit $fail
