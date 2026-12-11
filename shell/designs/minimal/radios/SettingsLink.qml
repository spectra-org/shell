import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../../../modules/settings"
import "../blocks"

// A popout's foot row into its Settings page (178): "Wi-Fi settings…".
// Opens the page the way `spectra settings <page>` does and closes the
// popout.
//   page: the Settings page; text; popouts: the bar's BarPopoutState
ListRow {
    id: row

    property string page: ""
    property string text: ""
    property var popouts: null

    implicitHeight: Look.control.sm
    radius: Look.radiusSmall
    Accessible.name: row.text
    onClicked: {
        Settings.request(row.page);
        row.popouts?.close();
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Look.space.sm
        anchors.rightMargin: Look.space.sm
        spacing: Look.space.md

        Icon {
            name: "settings"
            size: Look.icon.md
            color: Theme.onSurfaceVariant
        }
        Label {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: row.text
        }
        Icon {
            name: "chevron_right"
            size: Look.icon.md
            color: Theme.outline
        }
    }
}
