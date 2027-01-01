pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Spectra.Contracts
import Spectra.Design
import Spectra.Design.Minimal

// The battery popout (166 BP, PP1), inside BarPopout: the glyph, the
// percent and what it means (time left or to full), a level bar, the power
// source and the draw (when UPower knows it), why performance is limited,
// then the power profile as segments (a click switches; left out without
// power-profiles-daemon).
//   cfg, popouts: from the bar's host
//   info: the state shown (default: power@1's)
ColumnLayout {
    id: root

    property var cfg: null
    property var popouts: null
    property var info: power.state

    readonly property Power contract: Power {
        id: power
    }

    readonly property int percent: info?.percent ?? 0
    readonly property string level: BatteryRules.levelOf(info)
    readonly property bool charging: BatteryRules.charging(info)
    readonly property bool onAc: !(info?.onBattery ?? false)
    readonly property string time: BatteryRules.formatTime(info?.timeLeftS ?? 0)
    readonly property var rate: info?.rateW ?? null
    readonly property var profiles: info?.profiles ?? []
    readonly property string profile: info?.profile ?? ""
    readonly property var degraded: info?.degraded ?? null

    readonly property real naturalWidth: Look.barPopoutMaxWidth - 2 * Look.padding

    readonly property string status: {
        if (charging)
            return time !== "" ? "Charging · " + time + " to full" : "Charging";
        if (onAc) {
            const c = info?.charge ?? "";
            return c === "full" ? "Fully charged" : c === "pending" ? "Plugged in, not charging" : "Plugged in";
        }
        const left = time !== "" ? time + " left" : "";
        if (level === "critical")
            return "Critical" + (left !== "" ? " · " + left : "");
        if (level === "low")
            return "Low" + (left !== "" ? " · " + left : "");
        return left !== "" ? left : "On battery";
    }

    function profileName(p: string): string {
        if (p === "power-saver")
            return "Power saver";
        return p.length > 0 ? p.charAt(0).toUpperCase() + p.slice(1).replace(/-/g, " ") : p;
    }
    function profileIcon(p: string): string {
        return p === "performance" ? "rocket_launch" : p === "balanced" ? "balance" : p === "power-saver" ? "energy_savings_leaf" : "tune";
    }
    function degradedText(d: string): string {
        const why = d === "lap-detected" ? "on a lap" : d === "high-operating-temperature" ? "too hot" : d.replace(/-/g, " ");
        return "Performance limited · " + why;
    }

    spacing: Look.space.md

    BatteryTone {
        id: tone
        info: root.info
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Look.space.md

        Icon {
            name: BatteryRules.glyphOf(root.info)
            size: Look.icon.lg
            filled: true
            color: tone.icon
        }
        Label {
            role: "headlineLarge"
            tabular: true
            color: tone.number
            text: root.percent + " %"
        }
        Label {
            Layout.fillWidth: true
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            horizontalAlignment: Text.AlignRight
            wrapMode: Text.Wrap
            text: root.status
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Look.space.sm
        radius: Look.radiusFull
        color: Theme.surfaceContainerHigh

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, root.percent / 100))
            height: parent.height
            radius: Look.radiusFull
            color: tone.fill
        }
    }

    BatteryRow {
        Layout.fillWidth: true
        icon: root.onAc ? "power" : "battery_horiz_075"
        key: "Power source"
        value: root.onAc ? "AC adapter" : "Battery"
    }
    BatteryRow {
        Layout.fillWidth: true
        visible: root.rate !== null
        icon: "bolt"
        key: "Draw"
        value: root.rate === null ? "" : (root.charging ? "+" : "") + Number(root.rate).toFixed(1) + " W"
    }
    BatteryRow {
        Layout.fillWidth: true
        visible: root.degraded !== null && root.degraded !== ""
        icon: "warning"
        key: root.degradedText(root.degraded ?? "")
        warn: true
    }

    Rectangle {
        Layout.fillWidth: true
        visible: root.profiles.length > 0
        implicitHeight: Look.stroke.hairline
        color: Theme.outlineVariant
    }
    Label {
        visible: root.profiles.length > 0
        role: "label"
        color: Theme.onSurfaceVariant
        text: "Power profile"
    }
    Segmented {
        id: profileSwitch
        Layout.fillWidth: true
        visible: root.profiles.length > 0
        interactive: true
        // The full width, the current profile wider with its name (PP1).
        equal: true
        options: root.profiles.map(p => ({
                    icon: root.profileIcon(p),
                    text: p === root.profile ? root.profileName(p) : ""
                }))
        current: root.profiles.indexOf(root.profile)
        onPicked: index => {
            const p = root.profiles[index];
            if (p !== root.profile)
                power.setProfile(p);
        }
    }
    // A kit without chosenWeight (before the density release): all alike.
    Component.onCompleted: if ("chosenWeight" in profileSwitch)
        profileSwitch.chosenWeight = 2.1
}
