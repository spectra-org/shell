import QtQuick
import "../../../core"
import ".."
import "../blocks"

// A fixed card for pages walked one at a time (173 WV1; the welcome, later
// the settings window): the rail on the left, then three bands: the header
// (glyph, title on one line, text clamped to two), the page in a scrolling
// band, the action row (PanelActions). Its size is PanelLook.card, shrunk
// to fit `parent` and never grown by the page, so nothing moves between
// pages; the host centres it once.
//   icon, title, text: the header; rail: the rail (a PanelRail)
//   switchShown, switchOn, switched(): a switch at the header's right (a
//   radio's own, the settings window's Wi-Fi and Bluetooth)
//   page: the page's Component; pageItem: (read) the loaded page
//   the action row: backShown, backEnabled, extraText, extraIcon, skipShown, mainText,
//   mainIcon, mainEnabled, hint, lead; back(), extra(), skip(), main()
// A page with `fill: true` is made at least as tall as the band, so it can
// centre in it; others keep their own height.
// `windowed`: the frame is a window's whole content (the settings
// window): it fills `parent`, square and flat; the window is the card.
Surface {
    id: root

    property string icon: ""
    property string title: ""
    property string text: ""
    property Component rail: null
    property Component page: null
    property bool windowed: false
    property bool switchShown: false
    property bool switchOn: false
    readonly property alias pageItem: pageLoader.item
    readonly property alias railItem: railLoader.item
    readonly property real band: flick.height
    // What the header leaves free for the window's own buttons.
    readonly property real controlsReserve: windowed && controls.shown ? controls.width : 0

    property alias backShown: actionRow.backShown
    property alias backEnabled: actionRow.backEnabled
    property alias extraText: actionRow.extraText
    property alias extraIcon: actionRow.extraIcon
    property alias skipShown: actionRow.skipShown
    property alias mainText: actionRow.mainText
    property alias mainIcon: actionRow.mainIcon
    property alias mainEnabled: actionRow.mainEnabled
    property alias hint: actionRow.hint
    property alias lead: actionRow.lead
    signal switched
    signal back
    signal extra
    signal skip
    signal main

    width: windowed ? (parent?.width ?? PanelLook.window.width) : Math.min(PanelLook.card.width, (parent?.width ?? PanelLook.card.width) - 2 * PanelLook.edge)
    height: windowed ? (parent?.height ?? PanelLook.window.height) : Math.min(PanelLook.card.height, (parent?.height ?? PanelLook.card.height) - 2 * PanelLook.edge)
    radius: windowed ? 0 : Look.radiusLarge
    level: "normal"
    floating: !windowed
    bordered: !windowed

    Loader {
        id: railLoader
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: root.windowed ? 0 : Look.surfaceBorder
        width: PanelLook.rail
        sourceComponent: root.rail
        onLoaded: item.radius = Qt.binding(() => Math.max(0, root.radius - Look.surfaceBorder))
    }

    Item {
        id: pane
        anchors.left: railLoader.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom

        Item {
            id: header
            width: parent.width
            height: PanelLook.header

            // Moves the window where the desktop draws no title bar; the buttons at the header's end.
            WindowDragArea {
                anchors.fill: parent
            }
            WindowControls {
                id: controls
                visible: root.windowed && shown
                x: parent.width - Look.space.md - width
                y: Look.space.xl + (Look.control.lg - height) / 2
            }

            Rectangle {
                id: glyph
                x: Look.space.xxl
                y: Look.space.xl
                width: Look.control.lg
                height: width
                radius: width / 2
                color: Theme.primaryContainer

                Icon {
                    anchors.centerIn: parent
                    name: root.icon
                    size: Look.icon.lg
                    color: Theme.onPrimaryContainer
                }
            }
            Switch {
                id: headSwitch
                visible: root.switchShown
                anchors.right: parent.right
                anchors.rightMargin: Look.space.xxl + root.controlsReserve
                y: glyph.y + (glyph.height - height) / 2
                checked: root.switchOn
                accessibleName: root.title
                onToggled: root.switched()
            }
            Column {
                anchors.left: glyph.right
                anchors.leftMargin: Look.space.lg
                anchors.right: root.switchShown ? headSwitch.left : parent.right
                anchors.rightMargin: root.switchShown ? Look.space.lg : Look.space.xxl + root.controlsReserve
                y: Look.space.xl
                spacing: Look.space.xs

                Label {
                    width: parent.width
                    role: "headlineLarge"
                    elide: Text.ElideRight
                    text: root.title
                }
                Label {
                    width: parent.width
                    role: "body"
                    color: Theme.onSurfaceVariant
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    text: root.text
                }
            }
        }

        StyledFlickable {
            id: flick
            anchors.top: header.bottom
            anchors.bottom: actionRow.top
            width: parent.width
            clip: true
            contentWidth: width
            contentHeight: pageLoader.height + Look.space.lg
            boundsBehavior: Flickable.StopAtBounds

            Loader {
                id: pageLoader
                x: Look.space.xxl
                width: flick.width - 2 * Look.space.xxl
                height: (item?.fill ?? false) ? Math.max(item.implicitHeight, flick.height - Look.space.lg) : (item?.implicitHeight ?? 0)
                sourceComponent: root.page
                onSourceComponentChanged: flick.contentY = 0
            }
        }
        // Only while the page is longer than the band.
        Rectangle {
            visible: flick.contentHeight > flick.height
            x: parent.width - Look.space.md
            y: flick.y + flick.visibleArea.yPosition * flick.height
            width: PanelLook.scrollBar
            height: flick.visibleArea.heightRatio * flick.height
            radius: width / 2
            color: Theme.outlineVariant
        }

        PanelActions {
            id: actionRow
            anchors.bottom: parent.bottom
            width: parent.width
            onBack: root.back()
            onExtra: root.extra()
            onSkip: root.skip()
            onMain: root.main()
        }
    }
}
