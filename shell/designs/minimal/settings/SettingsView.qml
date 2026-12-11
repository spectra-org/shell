import QtQuick
import "../../../core"
import "../../../modules/settings"
import ".."
import "../blocks"
import "../panels"

// The settings window's content (178): WV1's frame filling the window, the
// grouped rail with its search, the page's header and band. Pages are
// placeholders until their steps are built.
FocusScope {
    id: root

    readonly property var words: Settings.words(Settings.page)
    // The search field (the gallery types into it).
    readonly property var search: frame.railItem?.field ?? null

    Keys.onPressed: event => {
        if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier) && root.search) {
            root.search.forceActiveFocus();
            event.accepted = true;
        }
    }

    PanelFrame {
        id: frame
        windowed: true
        icon: root.words.icon
        title: root.words.title
        text: root.words.sub
        rail: Component {
            SettingsRail {}
        }
        page: placeholder
        backShown: false
        skipShown: false
        mainText: ""
    }

    Component {
        id: placeholder
        SettingsPlaceholder {
            icon: root.words.icon
        }
    }
}
