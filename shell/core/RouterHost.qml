import QtQuick

// Loads and unloads the qs nodes the router starts and stops (196). A
// node's QML imports `Spectra.Contracts` (shell/contracts/import), so it
// shares the shell's types and this Router rather than copies of them.
QtObject {
    id: host

    property var router

    function load(node: string, path: string): void {
        if (node === router.shellNode)
            return;
        if (path !== "")
            router.paths[node] = path;
        if (router.loaded[node]) {
            router.register(node);
            return;
        }
        const c = Qt.createComponent("file://" + path, Component.PreferSynchronous);
        if (c.status === Component.Loading) {
            c.statusChanged.connect(() => finish(node, c));
            return;
        }
        finish(node, c);
    }

    function finish(node: string, c: var): void {
        const o = c.status === Component.Ready ? c.createObject(router) : null;
        if (!o) {
            const error = c.errorString() || "could not create its root object";
            console.warn("spectra: node " + node + ": " + error);
            router.send({
                type: "failed",
                node: node,
                error: error
            });
            return;
        }
        router.loaded[node] = o;
        router.register(node);
    }

    function unload(node: string): void {
        const o = router.loaded[node];
        if (!o)
            return;
        delete router.loaded[node];
        delete router.registered[node];
        router.send({
            type: "unregister",
            node: node
        });
        o.destroy();
    }
}
