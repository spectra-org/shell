#!/usr/bin/env bash
# The lock's fingerprint conversation (LockFingerprint.qml) in qs,
# off-screen and isolated, against stand-in PAM stacks of pam_permit,
# pam_deny, pam_echo and pam_faildelay in a temp config dir: never pam_fprintd,
# fprintd or the system's PAM files. Checks a match, give-ups, restarts,
# resting, the watchdog on a stuck conversation and that an abort ends the
# PAM process.
#   nix develop -c tools/lock-fingerprint-test/run.sh
# PAM_LIB: the folder with pam_permit.so (default: the system's).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
lib=${PAM_LIB:-/run/current-system/sw/lib/security}
[ -e "$lib/pam_permit.so" ] || {
    echo "run.sh: no pam_permit.so in $lib (set PAM_LIB)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-finger.XXXXXX")
trap 'rm -r "$rt"' EXIT
mkdir "$rt/cfg"
cp "$here/finger.qml" "$here/../../shell/modules/lock/LockFingerprint.qml" "$rt/cfg/"
stack() {
    mkdir -p "$rt/pam/$1"
    printf '%s\n' "${@:2}" >"$rt/pam/$1/spectra-lock-fingerprint"
}
stack match "auth required $lib/pam_echo.so Place your finger" "auth required $lib/pam_permit.so"
stack deny "auth required $lib/pam_deny.so"
stack timeout "auth required $lib/pam_echo.so Place your finger" "auth required $rt/no-such-module.so"
stack nomodule "auth required $rt/no-such-module.so"
stack stuck "auth required $lib/pam_faildelay.so delay=20000000" "auth required $lib/pam_deny.so"
stack hang "auth required $lib/pam_echo.so Place your finger" "auth required $lib/pam_faildelay.so delay=20000000" "auth required $lib/pam_deny.so"
log=$(env -i HOME="$HOME" PATH="$PATH" XDG_RUNTIME_DIR="$rt" QT_QPA_PLATFORM=offscreen \
    FINGER_PAM="$rt/pam" timeout 120 "$qs" -p "$rt/cfg/finger.qml" 2>&1) || true
grep -E "FINGER|ERROR|TypeError|ReferenceError|SyntaxError" <<<"$log" | sed 's/.*FINGER/FINGER/'
# The hung conversation was aborted: no PAM process of the probe is left.
if pgrep -f "$rt/cfg/finger.qml" >/dev/null; then
    echo "FINGER FAIL a PAM process outlived the probe"
    exit 1
fi
grep -q "FINGER OK" <<<"$log" || {
    tail -40 <<<"$log"
    exit 1
}
