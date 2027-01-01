pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../core"
import "../contracts" as Contracts
import "../contracts/views.js" as Shipped

// A host's slot for a node's view (view@1, 198): looks `view` up in
// views@1, shows it only if it fits `slot`, takes its fallback (or nothing)
// when it uses extras of another design, and loads it with `cfg` and
// `popouts`, kept bound. A design replaces a view by shipping
// `designs/<design>/views/<id>.qml` (listed in views.js by the generator).
// While the router is absent (no daemon yet, the gallery) the shipped nodes'
// views stand in.
//   view:    the view's id (the layout's entry, an indicator's popout),
//            `<id>:<arg>`, or a QML file of `node`
//   slot:    the slot's kind: "bar", "popout"
//   cfg:     the layout's table for the id
//   popouts: the host's popout state (null: none)
//   arg:     the view's argument (its `arg` property; from `view` unless
//            the host sets it); only a view that takes one declares it
//   monitor: the host's screen name; set only on a view that declares it
//   grouped: inside a host's group (the bar's pill); set the same way
//   host:    what the host says about itself, for the views that declare
//            `host` (the bar: {shareLook, shareAt}; null: nothing)
//   fakes:   {contract: scenario} a view runs its consumers against instead
//            of the router (gallery, probes); a view that reads one of
//            these contracts declares `fakes`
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
    readonly property bool isFile: view.endsWith(".qml")
    readonly property string viewId: isFile ? view : view.split(":")[0]
    property string arg: isFile || view.indexOf(":") < 0 ? "" : view.slice(view.indexOf(":") + 1)
    property string monitor: ""
    property bool grouped: false
    property var host: null
    property var fakes: null
    property string design: "minimal"
    // Each design's own views by design, and the designs' folder (a probe
    // sets its own).
    property var overrides: Shipped.overrides
    property string designs: Qt.resolvedUrl("../designs")
    readonly property alias item: shown.item
    readonly property bool empty: shown.status !== Loader.Ready || (shown.item?.empty ?? false)

    // The view's entry: {node, dir, file, reads, fits, extras, fallback}.
    readonly property var entry: {
        const e = views.absent ? Shipped.shipped[viewId] : views.state.views?.[viewId];
        if (!e)
            return null;
        if (!views.absent)
            return e;
        // A shipped view's `dir` is its folder's name: in the first
        // SPECTRA_NODES dir, else the package's nodes beside the shell.
        return Object.assign({}, e, {
            dir: Router.nodesDir() + "/" + e.dir
        });
    }
    readonly property string url: {
        // A file of `node` (an indicator's popout not yet a view).
        if (isFile)
            return node !== "" ? Router.nodeFile(node, view) : "";
        const e = entry;
        if (!e || e.fits.indexOf(slot) < 0)
            return "";
        if ((overrides[design] ?? []).indexOf(viewId) >= 0)
            return designs + "/" + design + "/views/" + viewId + ".qml";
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
        const props = {
            cfg: root.cfg,
            popouts: root.popouts
        };
        if (arg !== "")
            props.arg = arg;
        // At creation, so the first frame already shows the fake state.
        if (fakes !== null && (entry?.reads ?? []).some(c => c in fakes))
            props.fakes = fakes;
        shown.setSource(url, props);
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
        property: "host"
        value: root.host
        when: shown.item !== null && "host" in shown.item
    }
    Binding {
        target: shown.item
        property: "popouts"
        value: root.popouts
        when: shown.item !== null
    }
    Binding {
        target: shown.item
        property: "arg"
        value: root.arg
        when: shown.item !== null && root.arg !== ""
    }
    Binding {
        target: shown.item
        property: "fakes"
        value: root.fakes
        when: shown.item !== null && root.fakes !== null && "fakes" in shown.item
    }
    Binding {
        target: shown.item
        property: "monitor"
        value: root.monitor
        when: shown.item !== null && "monitor" in shown.item
    }
    Binding {
        target: shown.item
        property: "grouped"
        value: root.grouped
        when: shown.item !== null && "grouped" in shown.item
    }
}
