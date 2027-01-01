import QtQuick

// Pins a privacy@1 state (default the one the page's daemon state gives)
// while it exists, following it.
QtObject {
    property var state: FakePrivacy.live

    // Later: pinning changes Router.pinned, which the default state reads.
    onStateChanged: Qt.callLater(() => FakePrivacy.pin(state))
    Component.onCompleted: FakePrivacy.pin(state)
    Component.onDestruction: FakePrivacy.unpin()
}
