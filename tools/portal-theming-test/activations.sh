#!/usr/bin/env bash
# The D-Bus-activated `spectra-theming portal` stays up while it is used: on a
# private bus in tools/sandbox, Read is called every few seconds and the
# activations are counted (want 1). It ends only when `serve` takes the name,
# a revert removes theming's directory, or the bus goes.
#   nix develop -c tools/portal-theming-test/activations.sh [calls] [gap seconds]
# Uses $CARGO_TARGET_DIR (or target)/debug/spectra-theming; builds it if missing.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
bin=${CARGO_TARGET_DIR:-$repo/target}/debug/spectra-theming
[ -x "$bin" ] || (cd "$repo" && cargo build -q -p spectra-theming)
export PORTAL_BIN=$bin
. "$here/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"

calls=${1:-8}
gap=${2:-4}
rt=$XDG_RUNTIME_DIR/portal-test
mkdir -p "$rt/services" "$XDG_STATE_HOME/spectra/theming"
cat >"$rt/start.sh" <<EOF
#!/bin/sh
echo "\$\$" >>"$rt/activations"
exec "$PORTAL_BIN" portal 2>>"$rt/portal.log"
EOF
chmod +x "$rt/start.sh"
printf '[D-BUS Service]\nName=org.freedesktop.impl.portal.desktop.spectra\nExec=%s\n' "$rt/start.sh" >"$rt/services/portal.service"
cat >"$rt/bus.conf" <<EOF
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig><type>session</type><listen>unix:path=$rt/bus</listen>
<servicedir>$rt/services</servicedir>
<policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>
EOF
dbus-daemon --config-file="$rt/bus.conf" --nofork --nopidfile 2>/dev/null &
for _ in $(seq 50); do
    [ -S "$rt/bus" ] && break
    sleep 0.1
done
export DBUS_SESSION_BUS_ADDRESS=unix:path=$rt/bus
for _ in $(seq "$calls"); do
    busctl --user --timeout=5 call org.freedesktop.impl.portal.desktop.spectra /org/freedesktop/portal/desktop \
        org.freedesktop.impl.portal.Settings Read ss org.freedesktop.appearance color-scheme >/dev/null 2>&1 || true
    sleep "$gap"
done
n=$(wc -l <"$rt/activations")
echo "PORTAL activations: $n in $calls calls over $((calls * gap)) s"
[ -s "$rt/portal.log" ] && head -5 "$rt/portal.log"
[ "$n" = 1 ]
