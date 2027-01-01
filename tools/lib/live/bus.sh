# shellcheck shell=bash
# A private system bus (no service activation) for the fake system services.
# Also tools/router-test's.

#   live_system_bus <dir>
live_system_bus() {
    local _
    cat >"$1/system.conf" <<XML
<busconfig>
  <type>system</type>
  <listen>unix:path=$1/system_bus</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
XML
    dbus-daemon --config-file="$1/system.conf" --nofork --nopidfile >"$1/bus.log" 2>&1 &
    for _ in $(seq 50); do
        [ -S "$1/system_bus" ] && break
        sleep 0.1
    done
    export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$1/system_bus
    [ -S "$1/system_bus" ] || {
        echo "no private system bus; refusing to go on" >&2
        exit 1
    }
}
