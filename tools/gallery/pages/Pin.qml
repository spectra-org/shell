import QtQuick

// Pins a contract state while it exists, following it (Pins).
QtObject {
    id: root

    required property string contract
    required property var state

    // Later: pinning changes Router.pinned, which a derived state may read.
    onStateChanged: Qt.callLater(() => Pins.set(root.contract, root.state))
    Component.onCompleted: Pins.pin(contract, state)
    Component.onDestruction: Pins.unpin(contract)
}
