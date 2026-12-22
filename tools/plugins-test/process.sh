#!/usr/bin/env bash
# Process plugins live (184, tier 3): inside tools/sandbox a real daemon on the
# temp socket runs docs/examples/vpn-plugin.sh against a fake nmcli (no real
# NetworkManager) and two tiny plugins: one asking for api 2 (incompatible)
# and one that notifies and crashes (backing off). It checks the handshake,
# the value, a click, the wheel and a pick round trip, the menu, the
# notification, Restart, and that the daemon's exit stops the plugin's whole
# process group. About 20 s.
#   nix develop -c tools/plugins-test/process.sh   (needs a built spectra:
#   SPECTRA_BIN, else $CARGO_TARGET_DIR/debug/spectra, else target/debug/spectra)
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
: >"$rt/active"
# A fake nmcli: two VPNs and a Wi-Fi; `monitor` prints a line per change.
cat >"$rt/bin/nmcli" <<SH
#!/bin/sh
st=$rt/active
case "\$*" in
"-t -f NAME,TYPE connection show") printf 'home:wireguard\nwork:vpn\nwifi:802-11-wireless\n' ;;
"-t -f NAME,TYPE,STATE connection show --active")
    a=\$(cat \$st)
    if [ -n "\$a" ]; then printf '%s:wireguard:activated\n' "\$a"; fi ;;
"connection up id "*) echo "\$4" >\$st ;;
"connection down id "*) if [ "\$(cat \$st)" = "\$4" ]; then : >\$st; fi ;;
monitor)
    echo \$\$ >$rt/monitor.pid
    last=\$(cat \$st)
    while :; do
        sleep 0.1
        cur=\$(cat \$st)
        if [ "\$cur" != "\$last" ]; then echo changed; last=\$cur; fi
    done ;;
esac
exit 0
SH
cat >"$rt/bin/newer" <<'SH'
#!/bin/sh
echo '{"type":"hello","name":"newer","version":"9","api":"2.0"}'
sleep 60
SH
cat >"$rt/bin/crashy" <<'SH'
#!/bin/sh
echo '{"type":"hello","name":"crashy","version":"1","api":1}'
read -r _welcome
echo '{"type":"notify","summary":"crashy says hi","body":"then dies"}'
sleep 0.3
echo "crashy: on purpose" >&2
exit 3
SH
chmod +x "$rt/bin/"*

# A fake Hyprland (socat, empty answers): the daemon needs one.
sig=pp-fake
hypr=$XDG_RUNTIME_DIR/hypr/$sig
mkdir -p "$hypr"
printf '#!/bin/sh\ndd bs=256 count=1 >/dev/null 2>&1\necho "[]"\n' >"$rt/hypr.sh"
chmod +x "$rt/hypr.sh"
socat UNIX-LISTEN:"$hypr/.socket.sock",fork EXEC:"$rt/hypr.sh" 2>/dev/null &
socat UNIX-LISTEN:"$hypr/.socket2.sock",fork SYSTEM:'sleep 600' 2>/dev/null &

cfg=$rt/config.toml
sed '/^\[notifications\]/,/^enable/d' "$SPECTRA_CONFIG" >"$cfg"
cat >>"$cfg" <<TOML
[notifications]
enable = true
[bar]
entries = ["workspaces", "plugin:vpn", "plugin:newer", "plugin:crashy", "clock"]
[plugins.vpn]
src = "$rt/none"
exec = "$repo/docs/examples/vpn-plugin.sh"
on_demand = true
[plugins.newer]
src = "$rt/none"
exec = "newer"
[plugins.crashy]
src = "$rt/none"
exec = "crashy"
TOML

PATH=$rt/bin:$PATH SPECTRA_CONFIG=$cfg HYPRLAND_INSTANCE_SIGNATURE=$sig "$bin" daemon >"$rt/daemon.log" 2>&1 &
daemon=$!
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
p() { echo ".list[] | select(.name == \"$1\")"; }
until_state() {
    for _ in $(seq $((${2:-5} * 5))); do
        plugins | jq -e "$1" >/dev/null 2>&1 && return 0
        sleep 0.2
    done
    echo "plugins-test: FAIL (never) $1" >&2
    plugins | jq -c . >&2
    fail=1
}
sendw() { (
    sleep 0.3
    printf '%s\n' "$1"
    sleep 0.5
) | socat - UNIX-CONNECT:"$SPECTRA_SOCKET" >/dev/null 2>&1 || true; }
op() { sendw "{\"type\":\"plugin\",\"op\":\"$1\",\"name\":\"vpn\"${2:+,\"row\":$2}}"; }

until_state "($(p vpn) | .health == \"running\" and .program == \"running\") and .modules.vpn.text == \"off\" and (.modules.vpn.rows | length) == 3"
echo "hello:   $(plugins | jq -c "{vpn: (.modules.vpn | {text, private, menu, rows: [.rows[].label]}), list: [.list[] | {name, health}]}")"
op click
until_state '.modules.vpn.text == "home" and .modules.vpn.rows[0].checked'
op scroll_down
until_state '.modules.vpn.text == "work"'
op pick 2
until_state '.modules.vpn.text == "off"'
echo "clicks:  click → home, wheel → work, pick Disconnect → off"
until_state "$(p newer) | .health == \"incompatible\" and (.reason | test(\"needs api 2.0\"))"
until_state "$(p crashy) | .health == \"backing_off\" and (.reason | test(\"exit 3\"))"
echo "others:  $(plugins | jq -c '[.list[] | select(.name != "vpn") | {name, health, reason}]')"
hist=$( (
    sleep 0.3
    echo '{"type":"history"}'
    sleep 0.7
) | socat - UNIX-CONNECT:"$SPECTRA_SOCKET" | grep '"type":"history"' | tail -1 | jq -c '[.items[] | select(.summary | startswith("crashy:")) | .summary]')
case $hist in *'crashy: crashy says hi'*) echo "notify:  $hist" ;; *)
    echo "plugins-test: FAIL no notification from crashy: $hist" >&2
    fail=1
    ;;
esac
grep -q "hello: vpn 0.1.0, api 1.0" "$XDG_STATE_HOME/spectra/plugins/vpn.log" || {
    echo "plugins-test: FAIL the log lacks the hello" >&2
    fail=1
}
"$bin" plugin restart vpn
until_state "($(p vpn) | .health == \"running\") and .modules.vpn.text == \"off\""
echo "restart: $("$bin" plugin list | grep vpn)"

mon=$(cat "$rt/monitor.pid")
kill -TERM "$daemon"
for _ in $(seq 30); do
    kill -0 "$mon" 2>/dev/null || break
    sleep 0.2
done
if kill -0 "$mon" 2>/dev/null; then
    echo "plugins-test: FAIL the plugin's nmcli monitor outlived the daemon" >&2
    fail=1
else
    echo "exit:    the plugin's group is gone with the daemon"
fi
grep -E "plugins|panicked" "$rt/daemon.log" | sed 's/^/daemon: /' || true
[ $fail = 0 ] && echo "plugins-test: ok"
exit $fail
