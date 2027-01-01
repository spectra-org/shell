import QtQuick
import "../../../core"
import "../../../modules/cloudsync"
import ".."
import "../blocks"

// The bar's "nextcloud" entry (174 NB1): the sync's glyph (NextcloudGlyph).
// `show` "active": only while something happens (a run longer than 2 s, a
// conflict, an error, a pause, a sign-in needed); "always": also the quiet
// cloud while all is synced (NB2). Empty (no layout space) otherwise, and
// always without an account or a service. Hover opens the popout
// (NextcloudCard), a click pins it.
//   show:    [bar.nextcloud] show
//   popouts: the bar's BarPopoutState (null: no popout, e.g. the gallery)
//   plain:   inside the status pill (NextcloudGlyph's plain)
Item {
    id: root

    property string show: "active"
    property var popouts: null
    property bool plain: false

    readonly property string kind: Nextcloud.kind
    readonly property bool empty: kind === "" || (kind === "idle" && show !== "always")

    implicitHeight: glyph.implicitHeight

    readonly property var card: ({
            view: "nextcloud-popout"
        })

    function centre(): real {
        return root.mapToItem(null, 0, root.height / 2).y;
    }
    function pin(): void {
        if (root.popouts !== null)
            root.popouts.pin("view", "nextcloud", root.card, root.centre());
    }

    Accessible.role: Accessible.Button
    Accessible.name: "Nextcloud, " + root.kind
    Accessible.onPressAction: root.pin()

    HoverHandler {
        onHoveredChanged: {
            if (root.popouts === null)
                return;
            if (hovered)
                root.popouts.hover("view", "nextcloud", root.card, root.centre());
            else
                root.popouts.unhover("nextcloud");
        }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: root.pin()
    }

    NextcloudGlyph {
        id: glyph
        anchors.horizontalCenter: parent.horizontalCenter
        plain: root.plain
        kind: root.kind === "" ? "idle" : root.kind
        conflicts: Nextcloud.conflicts
    }
}
