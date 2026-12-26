import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../../../contracts" as Contracts
import "../blocks"
import "glyphs.js" as G

// The current network on a raised card: connected (bars, "Connected ·
// 92 %"), connecting (a sweep), limited (the sign-in page's button), wired,
// or none. Shared by the Wi-Fi popout and the Wi-Fi panel.
//   net: the Wi-Fi state (network@1's state); cfg: [bar.status] (portal_url)
//   hideNames: the network's name reads "Hidden while sharing"
Rectangle {
    id: root

    property var net: network.state
    property var cfg: null
    property bool hideNames: false

    readonly property var cur: net.current
    readonly property bool limited: cur !== null && !cur.connecting && (net.connectivity === "limited" || net.connectivity === "portal")

    Contracts.Network {
        id: network
    }

    implicitHeight: current.implicitHeight + 2 * Look.space.sm
    radius: Look.radiusSmall
    color: Theme.surfaceContainerHigh

    ColumnLayout {
        id: current
        x: Look.space.sm
        y: Look.space.sm
        width: parent.width - 2 * Look.space.sm
        spacing: Look.space.sm

        RowLayout {
            Layout.fillWidth: true
            spacing: Look.space.md

            Icon {
                id: curIcon
                name: root.cur ? (root.cur.connecting ? G.BARS[3] : G.wifiBars(root.cur.signal)) : root.net.wired ? "lan" : G.BARS[0]
                size: Look.icon.md
                filled: true
                color: root.cur ? (root.limited ? Theme.yellow : Theme.primary) : root.net.wired ? Theme.primary : Theme.outline

                SequentialAnimation on opacity {
                    running: root.cur?.connecting ?? false
                    loops: Animation.Infinite
                    onRunningChanged: if (!running)
                        curIcon.opacity = 1
                    NumberAnimation {
                        to: 0.35
                        duration: 600
                    }
                    NumberAnimation {
                        to: 1
                        duration: 600
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label {
                    Layout.fillWidth: true
                    role: "bodyStrong"
                    elide: Text.ElideRight
                    color: root.cur || root.net.wired ? Theme.onSurface : Theme.onSurfaceVariant
                    text: root.cur ? (root.hideNames ? "Hidden while sharing" : root.cur.name) : root.net.wired ? "Wired" : "Not connected"
                }
                Label {
                    Layout.fillWidth: true
                    role: "caption"
                    elide: Text.ElideRight
                    color: root.limited ? Theme.yellow : Theme.onSurfaceVariant
                    text: {
                        if (root.cur)
                            return root.cur.connecting ? "Connecting…" : root.limited ? "Limited · the network wants a sign-in" : "Connected · " + Math.round(root.cur.signal * 100) + " %";
                        if (root.net.wired) {
                            const s = root.net.wired.speed;
                            return "Connected" + (s > 0 ? " · " + (s >= 1000 ? s / 1000 + " Gb/s" : s + " Mb/s") : "") + " · Wi-Fi stays on as fallback";
                        }
                        return "Pick a network below";
                    }
                }
            }
            IconButton {
                visible: root.cur !== null
                kind: "tonal"
                size: "sm"
                icon: root.cur?.connecting ? "close" : "link_off"
                accessibleName: root.cur?.connecting ? "Cancel" : "Disconnect"
                onClicked: network.disconnect(root.cur.name)
            }
        }
        Sweep {
            visible: root.cur?.connecting ?? false
            Layout.fillWidth: true
        }
        Button {
            visible: root.limited
            Layout.fillWidth: true
            kind: "tonal"
            size: "sm"
            icon: "open_in_new"
            text: "Open the sign-in page"
            onClicked: AppScope.openUrl(root.cfg?.portal_url ?? "http://neverssl.com")
        }
    }
}
