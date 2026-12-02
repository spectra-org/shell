#!/usr/bin/env bash
# Proves tools/sandbox: whatever a command starts inside (a background job, a
# double-forked daemon) is gone once the wrapper ends, normally or by SIGINT,
# SIGTERM or SIGKILL; inside there is no installed spectra-*, no real session
# bus and no Wayland/Hyprland; /tmp is private (the host's lock files and
# /tmp/.X11-unix untouched) but a passed dir and /tmp/claude-$UID are shared;
# no /dev/input or DRM card nodes (with --vgem only vgem's), the render nodes stay. Starts and kills
# only its own processes.
#   tools/sandbox-test/run.sh
set -euo pipefail
set -m # background jobs keep SIGINT (a script's are started with it ignored)
sb=$(cd "$(dirname "$0")/.." && pwd)/sandbox
work=$(mktemp -d /tmp/sbx-test.XXXXXX)
claude=
cleanup() {
    rm -f -- "$work/ready" "$work/new/out/f"
    rmdir -- "$work/new/out" "$work/new" 2>/dev/null || true
    rmdir -- "$work"
    [ -z "$claude" ] || { rm -f -- "$claude/out" && rmdir -- "$claude"; }
}
trap cleanup EXIT
ready=$work/ready
fails=0
pass() { echo "ok   $*"; }
fail() {
    echo "FAIL $*"
    fails=$((fails + 1))
}
# Inside: a background sleeper and a double-forked (setsid, orphaned) one,
# marked by unique durations (sleep is coreutils' multi-call binary: no exec -a).
# The work dir is an argument, so the sandbox binds it in.
d=$((900000 + RANDOM))
tok="^sleep ${d}[12]$"
inner="sleep ${d}1 & setsid sh -c 'sleep ${d}2 &'; sleep 0.3; touch \"\$1/ready\""

check() {
    local name=$1 left
    sleep 0.5
    left=$(pgrep -af "$tok" || true)
    if [ -n "$left" ]; then
        fail "$name: still running: $left"
    else
        pass "$name: nothing left"
    fi
    rm -f "$ready"
}

# Normal end: the command exits right after starting both.
"$sb" bash -c "$inner" _ "$work"
[ -e "$ready" ] || fail "normal exit: the command did not run (or the passed dir is not shared)"
check "normal exit"

for sig in INT TERM KILL; do
    "$sb" bash -c "$inner; sleep 600" _ "$work" &
    pid=$!
    for _ in $(seq 50); do
        [ -e "$ready" ] && break
        sleep 0.1
    done
    n=$(pgrep -cf "$tok" || true)
    [ "$n" -ge 2 ] || fail "SIG$sig: only $n sleepers running before the signal"
    kill -s "$sig" "$pid"
    wait "$pid" 2>/dev/null || true
    check "SIG$sig to the wrapper ($n sleepers before)"
done

# shellcheck disable=SC2016 # expanded inside
out=$("$sb" sh -c 'command -v spectra-vault || echo none
    spectra-vault --version 2>&1 || echo "exit $?"
    [ -e "/run/user/$(id -u)/bus" ] && echo realbus || echo nobus
    echo "wl=${WAYLAND_DISPLAY:-} x=${DISPLAY:-} hypr=${HYPRLAND_INSTANCE_SIGNATURE:-}"' 2>&1)
sed 's/^/     inside: /' <<<"$out"
if grep -qx none <<<"$out" && grep -q 'exit 127' <<<"$out" && grep -qx nobus <<<"$out" &&
    grep -qx 'wl= x= hypr=' <<<"$out"; then
    pass "no installed spectra-vault, no real bus, no display inside"
else
    fail "isolation"
fi

# /tmp and /dev: a host /tmp file not named to the sandbox is invisible, a
# file written inside stays inside, the X lock and socket dir are its own.
host=$(mktemp /tmp/sbx-host.XXXXXX)
lock_before=$(stat -c '%i %Y %s' /tmp/.X0-lock 2>/dev/null || echo missing)
x11_host=$(stat -c '%d:%i' /tmp/.X11-unix 2>/dev/null || echo missing)
inner_file=/tmp/sbx-inner.$$.$RANDOM
# shellcheck disable=SC2016 # expanded inside
out=$(SBX_HOST=$host SBX_INNER=$inner_file "$sb" sh -c '
    [ -e "$SBX_HOST" ] && echo host-visible || echo host-hidden
    touch "$SBX_INNER"
    echo "x11=$(stat -c %d:%i /tmp/.X11-unix) entries=$(ls -A /tmp/.X11-unix | wc -l)"
    echo 4242 >/tmp/.X0-lock && echo lock-written
    echo "input=$(ls -A /dev/input 2>/dev/null | wc -l)"
    echo "card=$(ls /dev/dri 2>/dev/null | grep -c "^card")"
    echo "render=$(ls /dev/dri 2>/dev/null | grep -c "^renderD")"
    for n in /dev/dri/renderD*; do
        [ -e "$n" ] || break
        if : <>"$n"; then echo render-open; else echo render-closed; fi
        break
    done' 2>&1)
rm -f -- "$host"
sed 's/^/     inside: /' <<<"$out"
if grep -qx host-hidden <<<"$out"; then
    pass "/tmp inside differs: a host /tmp file is not visible"
else
    fail "/tmp inside: a host /tmp file is visible"
fi
if [ -e "$inner_file" ]; then
    rm -f -- "$inner_file"
    fail "/tmp inside: a file written inside appeared outside"
else
    pass "a file written to /tmp inside stays inside"
fi
x11_in=$(sed -n 's/^x11=\([^ ]*\) .*/\1/p' <<<"$out")
if [ -n "$x11_in" ] && [ "$x11_in" != "$x11_host" ] && grep -q ' entries=0$' <<<"$out"; then
    pass "/tmp/.X11-unix inside is its own and empty (host: $x11_host)"
else
    fail "/tmp/.X11-unix inside: ${x11_in:-none} (host: $x11_host)"
fi
lock_after=$(stat -c '%i %Y %s' /tmp/.X0-lock 2>/dev/null || echo missing)
if grep -qx lock-written <<<"$out" && [ "$lock_before" = "$lock_after" ]; then
    pass "writing /tmp/.X0-lock inside left the host's unchanged ($lock_after)"
else
    fail "/tmp/.X0-lock: the host's changed ($lock_before -> $lock_after) or none written inside"
fi
if grep -qx input=0 <<<"$out"; then pass "/dev/input is empty inside"; else fail "/dev/input inside"; fi
if grep -qx card=0 <<<"$out"; then pass "no DRM card nodes inside"; else fail "DRM card nodes inside"; fi
# --vgem keeps vgem's card node only (a VM's): never a real card.
vgem_host=0
for n in /dev/dri/card*; do
    [ -e "$n" ] || continue
    d=/sys/class/drm/${n##*/}/device
    [ "$(basename "$(readlink -f "$d")")" = vgem ] || [ "$(basename "$(readlink -f "$d/driver")")" = vgem ] && vgem_host=$((vgem_host + 1))
done
cards=$("$sb" --vgem sh -c 'ls /dev/dri 2>/dev/null | grep -c "^card"' 2>/dev/null || true)
if [ "$cards" = "$vgem_host" ]; then
    pass "--vgem: only vgem's card nodes inside ($cards)"
else
    fail "--vgem: $cards card nodes inside, $vgem_host of them vgem's on the host"
fi
host_render=$(find /dev/dri -maxdepth 1 -name 'renderD*' 2>/dev/null | wc -l)
if [ "$host_render" = 0 ]; then
    pass "no render node on the host (nothing to keep)"
elif grep -qx "render=$host_render" <<<"$out" && grep -qx render-open <<<"$out"; then
    pass "the host's $host_render render node(s) are there inside and open"
else
    fail "render nodes inside (the host has $host_render)"
fi

# The caller's /tmp/claude-$UID tree is shared, also for a path not passed in.
if [ -d "/tmp/claude-$(id -u)" ]; then
    claude=$(mktemp -d "/tmp/claude-$(id -u)/sbx-test.XXXXXX")
    # shellcheck disable=SC2016 # expanded inside
    SBX_CLAUDE=$claude "$sb" sh -c 'touch "$SBX_CLAUDE/out"'
    if [ -e "$claude/out" ]; then
        pass "a dir under /tmp/claude-$(id -u) is writable inside and visible outside"
    else
        fail "/tmp/claude-$(id -u) is not shared"
    fi
else
    echo "skip /tmp/claude-$(id -u) does not exist"
fi
# A passed output dir that does not exist yet: its nearest existing parent is
# bound, so the command can create it.
newout=$work/new/out
# shellcheck disable=SC2016 # expanded inside
"$sb" sh -c 'mkdir -p "$1" && touch "$1/f"' _ "$newout"
if [ -e "$newout/f" ]; then
    pass "a passed output dir that did not exist yet is created inside and visible outside"
else
    fail "a passed new output dir"
fi

if [ "$fails" = 0 ]; then
    echo "sandbox-test: all ok"
else
    echo "sandbox-test: $fails failed"
    exit 1
fi
