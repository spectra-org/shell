import QtQuick
import "../shell/core"

// One case beside others: builds its child with contract states of its own,
// which every client made while building keeps (ContractFakes.creating).
// A client made later (a popout opened on a click) sees the page's pins.
// Fills its parent, as the child would without it.
//   states: {contract: state, or the name of one of its scenarios}
//   item:   the built child
Item {
    id: root

    required property var states
    default property Component content
    property Item item: null

    anchors.fill: parent

    Component.onCompleted: {
        for (const c in states)
            ContractFakes.creating[c] = typeof states[c] === "string" ? ContractFakes.scenarios[c][states[c]].state : states[c];
        item = content.createObject(root);
        for (const c in states)
            delete ContractFakes.creating[c];
    }
}
