import QtQuick

// A design's own clock view for the probe: takes what the host sets.
Item {
    property var cfg
    property var popouts
    property string arg
    property string monitor
    readonly property string mark: "override"
    implicitHeight: 10
}
