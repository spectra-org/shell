import QtQuick
import "../shell/core"
import "../shell/modules/settings"
import "../shell/modules/displays"
import "../shell/designs/minimal"
import "../shell/designs/minimal/panels"
import "../shell/designs/minimal/settings"

// Settings › Displays (182 DS1) in the 1040 × 680 window, on the fake desk
// of three (FakeDisplays): the map over the selected monitor's options,
// the presets, Identify and ⋮ in the band.
//   (states) desk (kept, the main one selected), mirror (3 shows 2, 3
//   selected, unapplied), noinclude (kept, hyprland.lua doesn't load the
//   file), newset (a laptop and a projector never arranged), error (a
//   refused layout)
Page {
    id: page

    margin: 0

    readonly property var galleryStates: ({
            desk: {
                displays: FakeDisplays.desk()
            },
            mirror: {
                displays: FakeDisplays.desk()
            },
            noinclude: {
                displays: FakeDisplays.desk({
                    loaded: false
                })
            },
            newset: {
                displays: FakeDisplays.laptop({
                    new_set: true
                })
            },
            error: {
                displays: FakeDisplays.desk({
                    error: "DP-2 and DP-1 overlap"
                })
            }
        })

    Component.onCompleted: setup.start()
    Timer {
        id: setup
        interval: 100
        onTriggered: {
            Settings.show("displays");
            Displays.reset();
            if (Cells.variant === "mirror") {
                Displays.selected = "DP-3";
                Displays.set("DP-3", "mirror", "DP-2");
            }
        }
    }
    Component.onDestruction: Settings.close()

    Rectangle {
        width: PanelLook.window.width
        height: PanelLook.window.height
        color: Look.surfaceColor("normal")
        Component.onCompleted: Cells.add(Cells.variant, this)

        SettingsView {
            anchors.fill: parent
        }
    }
}
