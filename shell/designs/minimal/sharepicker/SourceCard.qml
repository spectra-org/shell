import QtQuick
import Quickshell
import "../../../core"
import "../blocks"
import ".."

// A window or workspace in SP1's grids (123): a still thumbnail, then the
// app icon (windows), a title line and a quiet line under it. The chosen
// one is tinted and ringed.
//   source, captures, shot, glyph (the thumbnail's stand-in), mock, appClass
//   ("" = no icon), title, subtitle, chosen, thumbHeight
//   clicked(), activated() (a double click)
Rectangle {
    id: root

    property var source: null
    property bool captures: false
    property int shot: 0
    property string glyph: ""
    property string appClass: ""
    property string title: ""
    property string subtitle: ""
    property bool chosen: false
    property int thumbHeight: 118
    // A workspace drawn from its windows ([{x, y, w, h} as fractions,
    // source, cls}]) when there is no still of it.
    property var mock: []

    signal clicked
    signal activated

    readonly property var entry: appClass !== "" ? DesktopEntries.heuristicLookup(appClass) : null
    readonly property string iconPath: {
        const i = entry?.icon ?? "";
        return i === "" ? "" : i.startsWith("/") ? "file://" + i : AppIcons.source(i);
    }

    implicitHeight: column.implicitHeight + 2 * Look.space.sm
    radius: Look.radiusNormal
    color: chosen ? Theme.primaryContainer : Theme.surface

    Column {
        id: column
        x: Look.space.sm
        y: Look.space.sm
        width: parent.width - 2 * Look.space.sm
        spacing: Look.space.sm

        // The ring sits beside the thumbnail, not in it: the thumbnail clips.
        Item {
            width: parent.width
            height: root.thumbHeight

            Thumb {
                id: thumb
                anchors.fill: parent
                radius: Look.radiusSmall
                source: root.source
                captures: root.captures
                shot: root.shot
                glyph: root.glyph

                WorkspaceMock {
                    anchors.fill: parent
                    visible: root.source === null && root.mock.length > 0
                    windows: root.mock
                    captures: root.captures
                    shot: root.shot
                }
            }

            SelectionRing {
                anchors.fill: thumb
                anchors.margins: -Look.stroke.ring
                radius: Look.radiusSmall + Look.stroke.ring
                shown: root.chosen
            }
        }

        Row {
            x: Look.space.xs
            width: parent.width - 2 * Look.space.xs
            spacing: Look.space.sm

            Item {
                visible: root.appClass !== ""
                width: Look.icon.lg
                height: Look.icon.lg
                anchors.verticalCenter: parent.verticalCenter

                // Loaded synchronously: the icon provider (image://icon) aborted qs in Qt's
                // image reader thread (QProxyIconEngine::isNull, a pure virtual call).
                Image {
                    id: appIcon
                    anchors.fill: parent
                    source: root.iconPath
                    sourceSize: Qt.size(Look.icon.lg * 2, Look.icon.lg * 2)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
                Icon {
                    anchors.centerIn: parent
                    visible: appIcon.status !== Image.Ready
                    name: "select_window"
                    size: Look.icon.md
                    color: Theme.onSurfaceVariant
                }
            }

            Column {
                width: parent.width - (root.appClass !== "" ? Look.icon.lg + Look.space.sm : 0)
                Label {
                    width: parent.width
                    role: "body"
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    color: root.chosen ? Theme.onPrimaryContainer : Theme.onSurface
                    text: root.title
                }
                Label {
                    width: parent.width
                    role: "caption"
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    color: Theme.onSurfaceVariant
                    text: root.subtitle
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
        onDoubleClicked: root.activated()
    }
}
