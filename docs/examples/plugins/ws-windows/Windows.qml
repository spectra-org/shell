import QtQuick
import Spectra

// The windows on `monitor`'s shown workspace, at most `max`.
QtObject {
    property string monitor: ""
    property int max: 5
    readonly property int workspace: Spectra.activeWorkspace(monitor)
    readonly property var all: Spectra.windowsOn(workspace)
    readonly property var shown: all.slice(0, max)
    readonly property int more: all.length - shown.length
}
