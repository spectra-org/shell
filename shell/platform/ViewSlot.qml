pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../core"
import "../contracts" as Contracts
import "../contracts/views.js" as Shipped

// A host's slot for a node's view (view@1, 198): looks `view` up in
// views@1, shows it only if it fits `slot`, takes its fallback (or nothing)
// when it uses extras of another design, and loads it with `cfg` and
// `popouts`, kept bound. While the router is absent (no daemon yet, the
// gallery) the shipped nodes' views stand in.
//   view:    the view's id (the layout's entry, an indicator's popout),
//            or a QML file of `node`
//   slot:    the slot's kind: "bar", "popout"
//   cfg:     the layout's table for the id
//   popouts: the host's popout state (null: none)
//   design:  the running design (its extras load)
//   empty:   nothing shown (no layout space)
Item {
    id: root

    required property string view
    required property string slot
    // The node whose file `view` names, when it is a file (`Popout.qml`).
    property string node: ""
    property var cfg: null
    property var popouts: null
    property string design: "minimal"
    readonly property alias item: shown.item
    readonly property bool empty: shown.status !== Loader.Ready || (shown.item?.empty ?? false)

    // The view's entry: {node, dir, file, reads, fits, extras, fallback}.
    readonly property var entry: {
        const e = views.absent ? Shipped.shipped[view] : views.state.views?.[view];
        if (!e)
            return null;
        if (!views.absent)
            return e;
        // A shipped view's `dir` is its folder's name: in the first
        // SPECTRA_NODES dir, else the package's nodes beside the shell.
        const nodes = (Quickshell.env("SPECTRA_NODES") || "").split(":")[0] || Quickshell.shellDir + "/../nodes";
        return Object.assign({}, e, {
            dir: nodes + "/" + e.dir
        });
    }
    readonly property string url: {
        // A file of `node` (an indicator's popout not yet a view).
        if (view.endsWith(".qml"))
            return node !== "" ? Router.nodeFile(node, view) : "";
        const e = entry;
        if (!e || e.fits.indexOf(slot) < 0)
            return "";
        const own = e.extras.every(x => x === design);
        const f = own ? e.file : (e.fallback ?? "");
        return f ? "file://" + e.dir + "/" + f : "";
    }

    implicitWidth: shown.item?.implicitWidth ?? 0
    implicitHeight: shown.item?.implicitHeight ?? 0

    Contracts.Views {
        id: views
    }

    onUrlChanged: load()
    Component.onCompleted: load()

    function load(): void {
        if (url === "") {
            shown.source = "";
            return;
        }
        shown.setSource(url, {
            cfg: root.cfg,
            popouts: root.popouts
        });
    }

    Loader {
        id: shown
        width: root.width
    }

    Binding {
        target: shown.item
        property: "cfg"
        value: root.cfg
        when: shown.item !== null
    }
    Binding {
        target: shown.item
        property: "popouts"
        value: root.popouts
        when: shown.item !== null
    }
}
