import QtQuick
import "../../../contracts" as Contracts
import "../../../contracts/views.js" as Shipped

// What a bar entry names: the views the nodes ship (views@1; the shipped
// ones while the router is absent), and the warning for an entry nothing
// fills.
QtObject {
    id: root

    readonly property var views: Contracts.Views {}

    // An entry `<view>:<arg>` is that view with an argument (`tray:chat`).
    function viewId(entry: string): string {
        return entry.split(":")[0];
    }
    function barView(entry: string): bool {
        const id = viewId(entry);
        const e = views.absent ? Shipped.shipped[id] : views.state.views?.[id];
        return (e?.fits ?? []).indexOf("bar") >= 0;
    }

    // No node ships it (a typo): said once per entry.
    property var warned: ({})
    function unfilled(entry: string): void {
        if (warned[entry])
            return;
        warned[entry] = true;
        console.warn("bar: nothing fills the entry \"" + entry + "\" (no indicator or view with that id)");
    }
}
