# shellcheck shell=bash
# The probe node (an own process over socat): every group's commands through
# the router, the replies in probe.out. A line "sleep N" pauses instead.

mkdir -p "$rt/nodes/probe"
cat >"$rt/nodes/probe/node.toml" <<TOML
name = "probe"
needs = ["modes@1", "network@1", "audio@1", "indicator@1", "power@1", "brightness@1", "bluetooth@1", "pairing@1", "workspaces@1", "tray@1"]
process = "own"
always = true
exec = ["$rt/nodes/probe/probe.sh"]
TOML
{
    printf '%s\n' '{"type":"router"}' '{"type":"register","node":"probe"}' 'sleep 3'
    for g in "${groups[@]}"; do
        if declare -F "commands_$g" >/dev/null; then "commands_$g"; fi
    done
} >"$rt/probe.in"
cat >"$rt/nodes/probe/probe.sh" <<SH
#!/bin/sh
{
    while read -r line; do
        case \$line in
        "sleep "*) sleep "\${line#sleep }" ;;
        *) printf '%s\n' "\$line" ;;
        esac
    done <"$rt/probe.in"
    sleep 600
} | socat - UNIX-CONNECT:"\$SPECTRA_SOCKET" >"$rt/probe.out"
SH
chmod +x "$rt/nodes/probe/probe.sh"
