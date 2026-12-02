#!/usr/bin/env bash
# Media clock test: a fake browser MPRIS player that sends
# its length late, drops it again, can't give its position at first and
# never signals Position, on a private bus; the shell's media module
# (PlayerClock) must show both times within 1 s of them being there and
# keep them. Run in the dev shell: nix develop -c tools/media-clock-test/run.sh
# Isolated: dbus-run-session, no Wayland/X/Hyprland, temp runtime and state.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
qs=${QS:-$(command -v qs)}
py=$(nix build --no-link --print-out-paths --impure --expr \
    "with (builtins.getFlake \"git+file://$repo\").inputs.nixpkgs.legacyPackages.\${builtins.currentSystem}; python3.withPackages (p: [p.dbus-python p.pygobject3])")/bin/python3

tmp=$(mktemp -d "${TMPDIR:-/tmp}/spectra-clock.XXXXXX")
trap 'rm -r -- "$tmp"' EXIT
mkdir -p "$tmp/state"

env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u DBUS_SESSION_BUS_ADDRESS \
    XDG_RUNTIME_DIR="$tmp" XDG_STATE_HOME="$tmp/state" SPECTRA_SOCKET="$tmp/s" QT_QPA_PLATFORM=offscreen \
    dbus-run-session -- sh -c '
        "$1" "$2/fake_player.py" "$3/start" &
        fake=$!
        sleep 0.3
        timeout 9 "$4" -p "$2/probe/shell.qml" >"$3/qs.log" 2>&1 || true
        wait "$fake" || true
    ' sh "$py" "$here" "$tmp" "$qs"

start=$(cat "$tmp/start")
grep -o 'CLOCK .*' "$tmp/qs.log" | awk -v s="$start" '
    function t(ms) { return (ms - s) / 1000 }
    {
        at = t($2); title = $3
        split($4, a, "="); pos = a[2]; split($5, b, "="); len = b[2]
        split($6, c, "="); qp = c[2]; split($7, d, "="); ql = d[2]
        printf "%5.2fs %-8s pos=%-6s len=%-6s | quickshell pos=%-6s len=%s\n", at, title, pos, len, qp, ql
        # Both times within 1 s of being available (length at 1.5 s,
        # position at 2 s), and kept when Metadata drops the length (3 s).
        if (at >= 3.0 && at < 4.9) { n1++; if (pos == "-" || len != "300.0") bad1++ }
        # The new track: its length at 5.5 s, shown by 6.5 s; position near
        # the time since the change.
        if (at >= 6.5 && at < 8.5) { n2++; if (len != "200.0" || pos == "-" || pos + 0 > at - 5 + 1.5 || pos + 0 < at - 5 - 1.5) bad2++ }
        if (ql == "-" && at >= 3.2 && at < 4.9) qslost++
    }
    END {
        if (n1 == 0 || n2 == 0) { print "FAIL: no samples (" n1 ", " n2 ")"; exit 1 }
        print "quickshell alone lost the length in " qslost + 0 " samples of track 1 after 3 s"
        if (bad1 || bad2) { print "FAIL: track 1 " bad1 + 0 "/" n1 " bad, track 2 " bad2 + 0 "/" n2 " bad"; exit 1 }
        print "PASS: both times shown and kept (" n1 " + " n2 " samples)"
    }' || {
    echo "--- qs log (tail)"
    tail -25 "$tmp/qs.log"
    exit 1
}

# Zen as read from a real session bus: Position 0 while
# Playing, never a length, no signals. No time may show (not "0:00").
env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u DBUS_SESSION_BUS_ADDRESS \
    XDG_RUNTIME_DIR="$tmp" XDG_STATE_HOME="$tmp/state" SPECTRA_SOCKET="$tmp/s" QT_QPA_PLATFORM=offscreen \
    dbus-run-session -- sh -c '
        "$1" "$2/fake_player.py" "$3/start" frozen &
        fake=$!
        sleep 0.3
        timeout 6 "$4" -p "$2/probe/shell.qml" >"$3/qs2.log" 2>&1 || true
        kill "$fake" 2>/dev/null || true
        wait "$fake" 2>/dev/null || true
    ' sh "$py" "$here" "$tmp" "$qs"

start=$(cat "$tmp/start")
grep -o 'CLOCK .*' "$tmp/qs2.log" | awk -v s="$start" '
    {
        at = ($2 - s) / 1000
        split($4, a, "="); split($5, b, "=")
        if (at >= 1.5) { n++; if (a[2] != "-" || b[2] != "-") { bad++; print "frozen: shows pos=" a[2] " len=" b[2] " at " at "s" } }
    }
    END {
        if (n == 0) { print "FAIL: frozen: no samples"; exit 1 }
        if (bad) { print "FAIL: frozen: " bad "/" n " samples show a time"; exit 1 }
        print "PASS: frozen player shows no time (" n " samples)"
    }' || {
    echo "--- qs log (tail)"
    tail -25 "$tmp/qs2.log"
    exit 1
}

# A live Zen sequence: no timeline, a pause/play gives
# 768 s of 2134 s, then a Metadata update of the same track drops the
# length and Position answers 0; then a real track change. The times must
# keep counting from the anchor and reset only at the track change.
env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u DBUS_SESSION_BUS_ADDRESS \
    XDG_RUNTIME_DIR="$tmp" XDG_STATE_HOME="$tmp/state" SPECTRA_SOCKET="$tmp/s" QT_QPA_PLATFORM=offscreen \
    dbus-run-session -- sh -c '
        "$1" "$2/fake_player.py" "$3/start" drop &
        fake=$!
        sleep 0.3
        timeout 9 "$4" -p "$2/probe/shell.qml" >"$3/qs3.log" 2>&1 || true
        kill "$fake" 2>/dev/null || true
        wait "$fake" 2>/dev/null || true
    ' sh "$py" "$here" "$tmp" "$qs"

start=$(cat "$tmp/start")
grep -o 'CLOCK .*' "$tmp/qs3.log" | awk -v s="$start" '
    {
        at = ($2 - s) / 1000
        split($4, a, "="); split($5, b, "="); pos = a[2]; len = b[2]
        printf "%5.2fs %-8s pos=%-7s len=%-7s %s %s\n", at, $3, pos, len, $6, $7
        if (at >= 1.0 && at < 1.9) { n0++; if (pos != "-") bad0++ }
        if (at >= 3.3 && at < 6.4) { n1++; want = 768 + at - 2.3; if (len != "2134.0" || pos == "-" || pos + 0 < want - 1.5 || pos + 0 > want + 1.5) bad1++ }
        if (at >= 7.5) { n2++; if (pos != "-") bad2++ }
    }
    END {
        if (!n0 || !n1 || !n2) { print "FAIL: drop: no samples"; exit 1 }
        if (bad0 || bad1 || bad2) { print "FAIL: drop: before " bad0 + 0 "/" n0 ", anchored " bad1 + 0 "/" n1 ", after the change " bad2 + 0 "/" n2 " bad"; exit 1 }
        print "PASS: drop: no time before the anchor, kept through the length drop, reset at the track change"
    }' || {
    echo "--- qs log (tail)"
    tail -25 "$tmp/qs3.log"
    exit 1
}

# SPECTRA_MEDIA_DEBUG=1: show a few of the clock's debug lines.
if [ "${SPECTRA_MEDIA_DEBUG:-}" = 1 ]; then grep -h -m4 "media:" "$tmp/qs.log" "$tmp/qs2.log" "$tmp/qs3.log"; fi
