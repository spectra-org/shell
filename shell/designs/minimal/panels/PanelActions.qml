import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The frame's action row in fixed slots: Back always drawn (disabled where
// there is no way back), an extra button of the page left of Skip, Skip's
// slot kept when it doesn't apply, the main button one fixed width
// whatever its label (kept, empty, without a label). Nothing moves between
// pages. The settings window has no Back (`backShown`); a page may put
// its own controls in Back's place (`lead`, the Displays page's presets).
//   backShown, backEnabled; lead; extraText, extraIcon; skipShown; mainText, mainIcon,
//   mainEnabled; hint (a quiet line after Back)
//   back(), extra(), skip(), main()
Item {
    id: root

    property bool backShown: true
    property bool backEnabled: true
    property string extraText: ""
    property string extraIcon: ""
    property bool skipShown: true
    property string mainText: "Continue"
    property string mainIcon: ""
    property bool mainEnabled: true
    property string hint: ""
    property Component lead: null

    signal back
    signal extra
    signal skip
    signal main

    implicitHeight: PanelLook.actions

    Rectangle {
        width: parent.width
        height: Look.stroke.hairline
        color: Theme.outlineVariant
    }

    Button {
        id: backButton
        objectName: "panel-back"
        anchors.left: parent.left
        anchors.leftMargin: Look.space.xl
        anchors.verticalCenter: parent.verticalCenter
        visible: root.backShown
        kind: "tonal"
        icon: "arrow_back"
        text: "Back"
        enabled: root.backEnabled
        onClicked: root.back()
    }
    Loader {
        id: leadLoader
        anchors.left: parent.left
        anchors.leftMargin: Look.space.xl
        anchors.verticalCenter: parent.verticalCenter
        active: !root.backShown && root.lead !== null
        sourceComponent: root.lead
    }
    Label {
        anchors.left: root.backShown ? backButton.right : leadLoader.active ? leadLoader.right : parent.left
        anchors.leftMargin: root.backShown || leadLoader.active ? Look.space.md : Look.space.xxl
        anchors.right: extraButton.visible ? extraButton.left : skipButton.left
        anchors.rightMargin: Look.space.md
        anchors.verticalCenter: parent.verticalCenter
        role: "bodySmall"
        color: Theme.onSurfaceVariant
        elide: Text.ElideRight
        text: root.hint
    }
    Button {
        id: extraButton
        anchors.right: skipButton.left
        anchors.rightMargin: Look.space.sm
        anchors.verticalCenter: parent.verticalCenter
        visible: root.extraText !== ""
        kind: "tonal"
        icon: root.extraIcon
        text: root.extraText
        onClicked: root.extra()
    }
    Button {
        id: skipButton
        objectName: "panel-skip"
        anchors.right: mainButton.left
        anchors.rightMargin: Look.space.sm
        anchors.verticalCenter: parent.verticalCenter
        // Its slot stays where Skip doesn't apply.
        opacity: root.skipShown ? 1 : 0
        enabled: root.skipShown
        kind: "tonal"
        text: "Skip"
        onClicked: root.skip()
    }
    Button {
        id: mainButton
        objectName: "panel-main"
        anchors.right: parent.right
        anchors.rightMargin: Look.space.xl
        anchors.verticalCenter: parent.verticalCenter
        width: PanelLook.main
        opacity: root.mainText !== "" ? 1 : 0
        enabled: root.mainEnabled && root.mainText !== ""
        icon: root.mainIcon
        text: root.mainText
        onClicked: root.main()
    }
}
