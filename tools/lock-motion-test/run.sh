#!/usr/bin/env bash
# Lock motion checks in qs, off-screen and isolated (no Wayland,
# Hyprland, D-Bus or daemon; SPECTRA_SOCKET points nowhere):
#   shell.qml    blur and push, in and out, values over time and end states
#   mapping.qml  each lock view shoots its own screen, never the primary's
#   frames.qml   no black frame from the view's creation to the end of the lock-in
#   mirror.qml   the content comes up on the lock-in as it goes down on the unlock
#   viewstart.qml a view that learns its screen late still brings the content up
#   message.qml  a message (wrong password, lockout, checking) moves nothing
#   keyring.qml  the keyring step after a finger (KR1): Esc and 10 s skip it
#   atonce.qml   a lock for a sleep or the start is whole at once (192)
#   failclosed.qml a wake, no state, a reconnect or a repeated request never ends a lock
# The start lock in a real nested Hyprland: boot.sh (not run here).
# nix develop -c tools/lock-motion-test/run.sh [probe...]   (default: all)
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-lockmotion.XXXXXX")
trap 'rm -r "$rt"' EXIT
status=0
probes=${*:-shell mapping frames mirror viewstart message keyring atonce failclosed}
mkdir -p "$rt/spectra"
for t in $probes; do
    # atonce: a Hyprland instance name for the start marker (no Hyprland runs).
    extra=()
    [ "$t" = atonce ] && extra=(HYPRLAND_INSTANCE_SIGNATURE=lockprobe)
    log=$(env -i HOME="$HOME" PATH="$PATH" XDG_RUNTIME_DIR="$rt" XDG_STATE_HOME="$rt/state" \
        SPECTRA_SOCKET="$rt/no-daemon.sock" QT_QPA_PLATFORM=offscreen "${extra[@]}" \
        timeout 30 "$qs" -p "$here/$t.qml" 2>&1) || true
    grep -E "LOCKMOTION|LOCKMAP|LOCKFRAMES|LOCKMIRROR|LOCKSTART|LOCKMSG|LOCKKEY|LOCKONCE|LOCKCLOSED|ERROR|TypeError|ReferenceError" <<<"$log" | sed -E 's/.*(LOCKMOTION|LOCKMAP|LOCKFRAMES|LOCKMIRROR|LOCKSTART|LOCKMSG|LOCKKEY|LOCKONCE|LOCKCLOSED)/\1/'
    grep -qE "LOCKMOTION OK|LOCKMAP OK|LOCKFRAMES OK|LOCKMIRROR OK|LOCKSTART OK|LOCKMSG OK|LOCKKEY OK|LOCKONCE OK|LOCKCLOSED OK" <<<"$log" || status=1
done
exit $status
