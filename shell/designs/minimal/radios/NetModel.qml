import Quickshell
import QtQuick

// The network rows, keyed by name: a new state from a scan updates the rows
// in place instead of rebuilding them, so an opened row keeps its typed
// password and the keyboard. While a row is open the order holds (new
// networks go last): the card does not move away under the pointer.
//   networks: network@1's list; held: a row is open
ScriptModel {
    id: root

    property var networks: []
    property bool held: false

    objectProp: "name"

    function refresh(): void {
        if (!held) {
            values = networks;
            return;
        }
        const left = new Map(networks.map(n => [n.name, n]));
        const out = [];
        for (const old of values) {
            const now = left.get(old.name);
            if (now) {
                out.push(now);
                left.delete(old.name);
            }
        }
        values = out.concat(Array.from(left.values()));
    }

    onNetworksChanged: refresh()
    onHeldChanged: refresh()
    Component.onCompleted: refresh()
}
