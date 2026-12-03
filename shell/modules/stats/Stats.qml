pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"

// Gaming-stats data derived from the daemon state. No visuals.
Singleton {
    id: root

    // Shown: game mode is on. Stats stay published (shown false) while the
    // game session is away; the overlay hides, the data stays.
    readonly property bool active: Daemon.state?.stats != null && Daemon.state.stats.shown !== false
    // The game session: {class, pid, started, away_since} (unix seconds) or null.
    readonly property var session: Daemon.state?.stats?.session ?? null
    // The panel's monitor (the one beside the game).
    readonly property string monitor: Daemon.state?.stats?.monitor ?? ""
    // The game's own monitor (the strip; screenshots).
    readonly property string gameMonitor: Daemon.state?.game?.monitor ?? ""
    // [gaming] dock: "replace" (a dock on the panel's edge slides out for it) or "stack".
    readonly property string dock: Daemon.state?.gaming?.dock ?? "replace"
    // [gaming.overlay]: place "panel" | "strip", the strip's edge.
    readonly property string place: Daemon.state?.gaming?.overlay ?? "panel"
    readonly property string stripEdge: Daemon.state?.gaming?.strip_edge ?? "top"
    // [gaming.mixer] voice: the voice chat apps' names.
    readonly property var voice: Daemon.state?.gaming?.voice ?? []

    // The side panel is on monitor `screen` at the dock's `edge`, and there
    // takes the widget dock's place ([gaming] dock = "replace").
    function panelOn(screen: string, edge: string): bool {
        return root.active && root.place === "panel" && root.monitor === screen && edge === "right";
    }
    function dockReplaced(screen: string, edge: string): bool {
        return root.panelOn(screen, edge) && root.dock !== "stack";
    }
    readonly property var cpu: Daemon.state?.stats?.cpu ?? null
    readonly property var ram: Daemon.state?.stats?.ram ?? null
    readonly property var gpu: Daemon.state?.stats?.gpu ?? null
    // {temp_c, clock_mhz, power_w, vram_used_gb, vram_total_gb}, each or null.
    readonly property var gpuDetail: Daemon.state?.stats?.gpu_detail ?? null
    // {fps, frametime_ms, low1, max_ms, graph} or null (no MangoHud log).
    readonly property var fps: Daemon.state?.stats?.fps ?? null
    // {enable, active, length_s, saved, error}.
    readonly property var clips: Daemon.state?.clips ?? null
    // The game's window class ("" when none) and, when a desktop entry
    // matches it, that entry's name (else the class). heuristicLookup is not
    // reactive: reading `applications.values` re-runs it once entries load.
    readonly property string gameClass: Daemon.state?.game?.class ?? session?.class ?? ""
    readonly property string gameName: {
        void DesktopEntries.applications.values;
        if (gameClass === "")
            return "";
        return DesktopEntries.heuristicLookup(gameClass)?.name || gameClass;
    }
    // The game's icon (desktop entry), "" when none.
    readonly property string gameIcon: {
        void DesktopEntries.applications.values;
        return gameClass === "" ? "" : DesktopEntries.heuristicLookup(gameClass)?.icon ?? "";
    }

    function saveClip(): void {
        Daemon.send({
            type: "clip_save"
        });
    }

    function screenshot(): void {
        if (gameMonitor !== "")
            Daemon.send({
                type: "screenshot_of",
                monitor: gameMonitor
            });
        else
            Daemon.send({
                type: "screenshot_monitor"
            });
    }

    // spectra:clip: saves the clip buffer from anywhere (the strip
    // has no buttons).
    GlobalShortcut {
        appid: "spectra"
        name: "clip"
        description: "Save the last seconds of the game (clips)"
        onPressed: root.saveClip()
    }
}
