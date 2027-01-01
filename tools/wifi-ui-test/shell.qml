import Quickshell
import QtQuick
import "shell/core"
import "shell/designs/minimal"
import "nodes/network" as NetworkNode
import "shell/designs/minimal/panels"

// The Wi-Fi popout and page on network@1: the network node's NetworkPopout, BarPopoutState
// and WifiPanel, the router's lines fed by hand over a stand-in socket
// (run.sh). Prints "WIFI OK <n>" or "WIFI FAIL ..." lines, then quits.
ShellRoot {
    id: root

    property int n: 0
    property int fails: 0
    property var sent: []
    property var card: null
    property var panel: null
    property var row: null
    property real signal: 0.5

    function eq(name, got, want) {
        n++;
        const g = JSON.stringify(got), w = JSON.stringify(want);
        if (g !== w) {
            fails++;
            console.log("WIFI FAIL " + name + ": got " + g + " want " + w);
        }
    }

    function net(name, strength, secure, known) {
        return {
            name: name,
            signal: strength,
            secure: secure,
            known: known,
            connecting: false
        };
    }
    function state(networks) {
        return {
            present: true,
            enabled: true,
            hardware: true,
            connectivity: "full",
            wired: null,
            scanning: true,
            current: null,
            networks: networks,
            failed: null
        };
    }
    function feed(type, data) {
        Router.handle(JSON.stringify(Object.assign({
            type: type,
            node: "shell",
            contract: "network@1"
        }, data)));
    }
    // A scan's patch: other strengths, the order turned.
    function patch() {
        signal = signal === 0.5 ? 0.9 : 0.5;
        feed("patch", {
            patch: {
                networks: [net("Cafe", signal, false, false), net("Neighbour", 0.7, true, false)]
            }
        });
    }

    // The NetItem showing `name` under `item`.
    function find(item, name) {
        if (!item)
            return null;
        if (item.entry?.name === name && typeof item.focusField === "function")
            return item;
        for (const c of item.children ?? []) {
            const f = find(c, name);
            if (f)
                return f;
        }
        return null;
    }
    function input(item) {
        if (!item)
            return null;
        if (item.echoMode !== undefined)
            return item;
        for (const c of item.children ?? []) {
            const f = input(c);
            if (f)
                return f;
        }
        return null;
    }
    function commands(name) {
        return sent.filter(m => m.type === "command" && m.name === name);
    }

    function steps(what, host, popup) {
        return [() => {
                row = find(host(), "Neighbour");
                eq(what + ": the row is there", row !== null, true);
                popup?.();
                row.picked();
            }, () => {
                if (popup) {
                    eq(what + ": the popout stays open", popouts.shown, true);
                    eq(what + ": pinned (takes the keyboard)", popouts.pinned, true);
                }
                eq(what + ": the row is open", row?.open, true);
                eq(what + ": the field has focus", input(row)?.activeFocus, true);
                input(row)?.insert(0, "hunter2");
                patch();
            }, () => {
                patch();
            }, () => {
                const now = find(host(), "Neighbour");
                eq(what + ": patches keep the row", now === row, true);
                eq(what + ": patches keep the typed text", input(now)?.text, "hunter2");
                eq(what + ": patches keep the focus", input(now)?.activeFocus, true);
                eq(what + ": the row shows the new state", find(host(), "Cafe")?.entry.signal, signal);
                sent = [];
                now?.submit();
                const c = commands("connect");
                eq(what + ": one connect", c.length, 1);
                Router.handle(JSON.stringify({
                    type: "send_args",
                    id: c[0]?.id ?? 0
                }));
                eq(what + ": connect carries name and password", commands("connect")[1]?.args, {
                    name: "Neighbour",
                    psk: "hunter2"
                });
                eq(what + ": still open while connecting", find(host(), "Neighbour")?.open, true);
            }];
    }

    readonly property var script: [() => {
            Router.sock = {
                connected: true,
                write: s => sent = sent.concat([JSON.parse(s)]),
                flush: () => {}
            };
            Router.registered = {
                shell: true
            };
            card = cardComponent.createObject(cardHost.contentItem);
        }, () => {
            feed("snapshot", {
                state: state([net("Neighbour", 0.7, true, false), net("Cafe", 0.5, false, false)])
            });
        },
        // Hover opens the popout, then a row is picked.
        ...steps("hover-opened", () => card, () => popouts.hover("wifi", "wifi", null, 100)), () => {
            popouts.close();
            eq("closed popout: no row stays open", card.opened, "");
            eq("closed popout: the password is gone", input(find(card, "Neighbour"))?.text, "");
        },
        // The glyph was clicked (pinned), then a row is picked.
        ...steps("pinned", () => card, () => popouts.pin("wifi", "wifi", null, 100)), () => {
            card.destroy();
            panel = panelComponent.createObject(cardHost.contentItem);
        }, () => {}, ...steps("settings page", () => panel, null)]

    property int step: 0
    Timer {
        interval: 100
        running: true
        repeat: true
        onTriggered: {
            if (root.step < root.script.length) {
                try {
                    root.script[root.step]();
                } catch (e) {
                    root.fails++;
                    console.log("WIFI FAIL step " + root.step + ": " + e);
                }
                root.step++;
                return;
            }
            console.log(root.fails === 0 ? "WIFI OK " + root.n : "WIFI FAIL " + root.fails + " of " + root.n);
            Qt.quit();
        }
    }

    BarPopoutState {
        id: popouts
    }

    Component {
        id: cardComponent
        NetworkNode.NetworkPopout {
            width: 360
            popouts: root.barPopouts
        }
    }
    readonly property var barPopouts: popouts
    Component {
        id: panelComponent
        WifiPanel {
            width: 600
        }
    }

    FloatingWindow {
        id: cardHost
        implicitWidth: 360
        implicitHeight: 700
    }
}
