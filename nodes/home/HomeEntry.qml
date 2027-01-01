import QtQuick
import Spectra.Design.Minimal

// The bar's "home" entry: the home package's entry, or with no account and
// `[apps.home] no_account = "connect"` the app's connect pill.
//   cfg, popouts: from the bar's host
Item {
    id: root

    property var cfg: null
    property var popouts: null

    readonly property bool connects: !add.empty
    readonly property bool empty: !connects && entry.empty

    implicitHeight: connects ? add.implicitHeight : entry.implicitHeight

    AppConnectEntry {
        id: add
        app: "home"
        width: root.width
        visible: !empty
    }
    HomeBarEntry {
        id: entry
        width: root.width
        visible: !root.connects && !empty
        popouts: root.popouts === null || root.connects ? null : asView
    }

    // The package's entry asks for its popout by kind; here the popout is
    // the view `home-popout`.
    QtObject {
        id: asView

        readonly property var shows: ({
                view: "home-popout",
                cfg: root.cfg
            })

        function hover(kind: string, key: string, data: var, y: real): void {
            root.popouts.hover("view", key, shows, y);
        }
        function unhover(key: string): void {
            root.popouts.unhover(key);
        }
        function pin(kind: string, key: string, data: var, y: real): void {
            root.popouts.pin("view", key, shows, y);
        }
    }
}
