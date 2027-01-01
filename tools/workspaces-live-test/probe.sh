# shellcheck shell=bash
# The probe run.sh adds: a QML node in the shell's qs, a consumer of
# workspaces@1 that logs how much later than Quickshell's monitor binding the
# state shows a new active workspace ("WSLAT <id> <ms>").

mkdir -p "$rt/nodes/wsprobe"
cat >"$rt/nodes/wsprobe/node.toml" <<'TOML'
name = "wsprobe"
needs = ["workspaces@1"]
process = "qs"
always = true
TOML
cat >"$rt/nodes/wsprobe/Node.qml" <<'QML'
import QtQuick
import Quickshell.Hyprland
import Spectra.Contracts

Workspaces {
    id: probe
    node: "wsprobe"
    property var seen: ({})
    property int shown: -1
    readonly property int direct: Hyprland.monitors.values[0]?.activeWorkspace?.id ?? 0
    onDirectChanged: seen[direct] = Date.now()
    onStateChanged: {
        const a = state.monitors?.[0]?.active ?? 0;
        if (a === shown)
            return;
        shown = a;
        if (seen[a])
            console.warn("WSLAT " + a + " " + (Date.now() - seen[a]));
    }
}
QML
