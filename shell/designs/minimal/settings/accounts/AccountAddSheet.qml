pragma ComponentBehavior: Bound

import QtQuick
import "../../calendar"
import "../../home"
import "../../music"
import "../../nextcloud"

// The add / sign-in steps of an app, as they are in the app (its own
// steps, Back or Cancel and the primary button): the content of the
// settings window's sheet.
//   app; again: the account to sign in again ("": a new one)
//   done(); focusFirst()
Item {
    id: root

    property string app: ""
    property string again: ""

    signal done

    function focusFirst(): void {
        loader.item?.focusFirst();
    }
    function find(name: string): var {
        return name === "" ? null : AppAccounts.provider(app)?.find(name) ?? null;
    }

    Loader {
        id: loader
        anchors.fill: parent
        sourceComponent: ({
                nextcloud: nextcloud,
                calendar: calendar,
                music: music,
                home: home
            })[root.app] ?? null
        onLoaded: Qt.callLater(root.focusFirst)
    }

    Component {
        id: nextcloud
        NextcloudAccountAdd {
            again: root.find(root.again)
            onFinished: root.done()
            onCancelled: root.done()
        }
    }
    Component {
        id: calendar
        CalendarAccountAdd {
            again: root.find(root.again)
            onFinished: root.done()
            onCancelled: root.done()
        }
    }
    Component {
        id: music
        MusicAccountAdd {
            again: root.find(root.again)
            onFinished: root.done()
            onCancelled: root.done()
        }
    }
    Component {
        id: home
        HomeAccountAdd {
            again: root.find(root.again)
            onFinished: root.done()
            onCancelled: root.done()
        }
    }
}
