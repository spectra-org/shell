import Quickshell
import QtQuick

// The network (or Bluetooth device) rows, keyed by name (or `key`): a new
// state from a scan updates the rows in place instead of rebuilding them,
// so an opened row keeps its typed password and the keyboard. While a row
// is open the order holds (new ones go last): the card does not move away
// under the pointer.
//   networks: network@1's list (or bluetooth@1's devices); held: a row is
//             open; key: the field that names a row (default "name")
ScriptModel {
    id: root

    property var networks: []
    property bool held: false
    property string key: "name"

    objectProp: key

    function refresh(): void {
        if (!held) {
            values = networks;
            return;
        }
        const left = new Map(networks.map(n => [n[root.key], n]));
        const out = [];
        for (const old of values) {
            const now = left.get(old[root.key]);
            if (now) {
                out.push(now);
                left.delete(old[root.key]);
            }
        }
        values = out.concat(Array.from(left.values()));
    }

    onNetworksChanged: refresh()
    onHeldChanged: refresh()
    Component.onCompleted: refresh()
}
