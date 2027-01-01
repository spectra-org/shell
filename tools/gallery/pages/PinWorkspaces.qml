import QtQuick

// Pins a workspaces@1 state (default the desk fake) while it exists.
QtObject {
    property var state: FakeWorkspaces.desk

    Component.onCompleted: FakeWorkspaces.pin(state)
    Component.onDestruction: FakeWorkspaces.unpin()
}
