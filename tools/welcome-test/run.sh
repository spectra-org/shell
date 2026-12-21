#!/usr/bin/env bash
# The welcome's daemon side, live (173): inside tools/sandbox a real daemon
# on the temp socket with a fake Hyprland (socat, empty answers),
# notifications on the sandbox's
# private bus and [[welcome.extra]] fake commands. It asks the welcome to
# show (`shown`), then prints state.welcome's checks and fails when
# they are not as expected. systemctl has no user manager here: the
# signed-in target is only logged.
#   nix develop -c tools/welcome-test/run.sh   (needs target/debug/spectra or SPECTRA_BIN)
set -euo pipefail
. "$(dirname "$(readlink -f "$0")")/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"

repo=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)
bin=${SPECTRA_BIN:-$repo/target/debug/spectra}
[ -x "$bin" ] || {
    echo "welcome-test: no daemon at $bin (cargo build -p spectra, or set SPECTRA_BIN)" >&2
    exit 2
}
rt=$(mktemp -d)
sig=wt-fake
hypr=$XDG_RUNTIME_DIR/hypr/$sig
mkdir -p "$hypr"
cat >"$rt/hypr.sh" <<'SH'
#!/bin/sh
# One request per connection, no newline: read what came, answer it.
dd bs=256 count=1 >/dev/null 2>&1
echo '[]'
SH
chmod +x "$rt/hypr.sh"
socat UNIX-LISTEN:"$hypr/.socket.sock",fork EXEC:"$rt/hypr.sh" 2>/dev/null &
socat UNIX-LISTEN:"$hypr/.socket2.sock",fork SYSTEM:'sleep 600' 2>/dev/null &

cfg=$rt/config.toml
sed '/^\[notifications\]/,/^enable/d' "$SPECTRA_CONFIG" >"$cfg"
cat >>"$cfg" <<'TOML'
[notifications]
enable = true
[welcome]
signed_in_timeout_min = 0
[[welcome.extra]]
name = "passes"
check = ["true"]
[[welcome.extra]]
name = "fails"
check = ["sh", "-c", "exit 3"]
fix = "do the thing"
help = "https://example.org/help"
[[welcome.extra]]
name = "too slow"
check = ["sleep", "30"]
TOML

# WELCOME_TEST_KEYRING=1 (gnome-keyring on PATH, e.g. nix shell nixpkgs#gnome-keyring -c …): one on
# the private bus with a throwaway login keyring in the temp HOME, so the
# provider and the default collection are read from a real Secret Service.
keyring=
if [ -n "${WELCOME_TEST_KEYRING:-}" ] && command -v gnome-keyring-daemon >/dev/null; then
    keyring=1
    printf throwaway | gnome-keyring-daemon --unlock --foreground --components=secrets >"$rt/keyring.log" 2>&1 &
    for _ in $(seq 50); do
        busctl --user status org.freedesktop.secrets >/dev/null 2>&1 && break
        sleep 0.1
    done
fi

SPECTRA_CONFIG=$cfg HYPRLAND_INSTANCE_SIGNATURE=$sig "$bin" daemon >"$rt/daemon.log" 2>&1 &
for _ in $(seq 50); do
    [ -S "$SPECTRA_SOCKET" ] && break
    sleep 0.1
done
[ -S "$SPECTRA_SOCKET" ] || {
    echo "welcome-test: the daemon did not start:" >&2
    tail -20 "$rt/daemon.log" >&2
    exit 1
}

# `shown`, then the states for 8 s (the slow extra times out after 5).
out=$( (
    sleep 0.5
    echo '{"type":"welcome","op":"shown"}'
    sleep 8
) | socat - UNIX-CONNECT:"$SPECTRA_SOCKET" | grep '"type":"state"' | tail -1)
w=$(printf '%s' "$out" | jq -c '.welcome')
printf '%s' "$w" | jq -r '.checks[] | "check:  \(.id) \(.status) \(.detail)"'
echo "status: $("$bin" welcome status | jq -c '{done, due, checking}')"

fail=0
expect() {
    printf '%s' "$w" | jq -e "$1" >/dev/null || {
        echo "welcome-test: FAIL $1" >&2
        fail=1
    }
}
expect 'has("keys") | not'
expect '.checking == false'
if [ -n "$keyring" ]; then
    expect '.checks[] | select(.id == "secrets") | .status == "ok" and .detail == "GNOME Keyring" and .fix == null'
    expect '.checks[] | select(.id == "keyring") | .status == "ok"'
else
    expect '.checks[] | select(.id == "secrets") | .status == "fail"'
    expect '[.checks[] | select(.id == "keyring")] | length == 0'
fi
expect '.checks[] | select(.id == "notifications") | .status == "ok"'
expect '.checks[] | select(.id == "extra:0") | .status == "ok"'
expect '.checks[] | select(.id == "extra:1") | .status == "fail" and .detail == "sh: exit 3" and .fix == "do the thing"'
expect '.checks[] | select(.id == "extra:2") | .status == "fail" and (.detail | test("no answer"))'
grep -q "welcome" "$rt/daemon.log" && grep "welcome" "$rt/daemon.log" | sed 's/^/daemon: /'
[ $fail = 0 ] && echo "welcome-test: ok"
exit $fail
