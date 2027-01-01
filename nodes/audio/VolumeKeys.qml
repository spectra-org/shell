import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.modules.bar

// The volume keys: the default output by the focused monitor's
// `[bar.audio] step` up to its `max` (a step unmutes), mute and mic mute.
// Each press shows its level, also when the value cannot move.
Scope {
    id: root

    // The audio node (Node.qml) and its level@1 provider.
    required property var adapter
    required property var levels

    function step(dir: int): void {
        const a = BarConfig.forScreen(Hyprland.focusedMonitor?.name ?? "").audio ?? {};
        const step = Number(a.step) > 0 ? Number(a.step) : 0.05;
        adapter.change(dir * step, a.max ?? 1);
        levels.show("volume");
    }

    function toggle(id: string): void {
        adapter.toggle(id === "mic");
        levels.show(id);
    }

    GlobalShortcut {
        appid: "spectra"
        name: "volume_up"
        description: "Raise the output volume by [bar.audio] step"
        onPressed: root.step(1)
    }

    GlobalShortcut {
        appid: "spectra"
        name: "volume_down"
        description: "Lower the output volume by [bar.audio] step"
        onPressed: root.step(-1)
    }

    GlobalShortcut {
        appid: "spectra"
        name: "volume_mute"
        description: "Mute or unmute the output"
        onPressed: root.toggle("volume")
    }

    GlobalShortcut {
        appid: "spectra"
        name: "mic_mute"
        description: "Mute or unmute the microphone"
        onPressed: root.toggle("mic")
    }
}
